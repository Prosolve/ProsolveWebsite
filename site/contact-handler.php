<?php
// Prosolve Software enquiry form handler.
// Receives the contact.html form, validates it, applies spam/abuse checks and emails the enquiry.
// Responds with JSON when called by the page's JavaScript, otherwise redirects back to contact.html.
// Mail is sent by authenticated SMTP, From the mailbox that logs in, so it is SPF-aligned and DKIM-signed
// for that mailbox's domain. There is deliberately no fallback to PHP mail(), which is neither.

declare(strict_types=1);

use PHPMailer\PHPMailer\PHPMailer;
use PHPMailer\PHPMailer\Exception as MailerException;

require __DIR__ . '/includes/PHPMailer/Exception.php';
require __DIR__ . '/includes/PHPMailer/PHPMailer.php';
require __DIR__ . '/includes/PHPMailer/SMTP.php';

date_default_timezone_set('Europe/London');
$config = require __DIR__ . '/includes/config.php';

$wantsJson = stripos($_SERVER['HTTP_ACCEPT'] ?? '', 'application/json') !== false;

function respond(bool $ok, string $message = '', array $errors = []): void
{
    global $wantsJson;
    if ($wantsJson) {
        http_response_code($ok ? 200 : ($errors ? 422 : 500));
        header('Content-Type: application/json; charset=utf-8');
        header('Cache-Control: no-store');
        echo json_encode(['ok' => $ok, 'message' => $message, 'errors' => (object) $errors]);
    } else {
        header('Location: contact.html?status=' . ($ok ? 'sent' : 'error') . '#main', true, 303);
    }
    exit;
}

if (($_SERVER['REQUEST_METHOD'] ?? '') !== 'POST') {
    header('Allow: POST', true, 405);
    exit('Method not allowed');
}

// Single-line text field: trimmed, control characters (including CR/LF) removed, length-capped.
function field(string $name, int $max): string
{
    $v = $_POST[$name] ?? '';
    if (!is_string($v)) return '';
    $v = preg_replace('/[\x00-\x1F\x7F]+/u', ' ', $v) ?? '';
    return mb_substr(trim($v), 0, $max);
}

$types = [
    'project'     => 'New software project',
    'openinsight' => 'OpenInsight / Revelation',
    'support'     => 'Support for existing software',
    'general'     => 'General enquiry',
];

$name    = field('name', 100);
$org     = field('organisation', 150);
$email   = field('email', 254);
$phone   = field('phone', 30);
$type    = field('enquiry_type', 20);
$type    = isset($types[$type]) ? $type : 'general';
$message = is_string($_POST['message'] ?? null) ? $_POST['message'] : '';
$message = mb_substr(trim(str_replace(["\r\n", "\r"], "\n", preg_replace('/[\x00-\x09\x0B-\x1F\x7F]+/u', '', $message) ?? '')), 0, 5000);

// --- Spam checks: silently "succeed" so bots get no signal ---
if (field('website', 200) !== '') {
    respond(true);
}
$started = (int) field('started', 20);
if ($started > 0 && (time() * 1000 - $started) < $config['min_seconds_to_submit'] * 1000) {
    respond(true);
}

// --- Validation ---
$errors = [];
if ($name === '') $errors['name'] = 'Please enter your name.';
if ($email === '') {
    $errors['email'] = 'Please enter your email address.';
} elseif (!filter_var($email, FILTER_VALIDATE_EMAIL)) {
    $errors['email'] = 'Please enter a valid email address.';
}
if ($phone !== '' && !preg_match('/^[0-9 +()\-]{6,30}$/', $phone)) {
    $errors['phone'] = 'Please enter a valid phone number, or leave this blank.';
}
if ($message === '') {
    $errors['message'] = 'Please tell us a little about what you need.';
} elseif (preg_match_all('~https?://~i', $message) > 3) {
    $errors['message'] = 'Please include no more than three web links in your message.';
}
if ($errors) {
    respond(false, 'Please correct the highlighted fields and try again.', $errors);
}

// --- Rate limiting by hashed IP address (no raw IPs are stored) ---
$dir = __DIR__ . '/includes/ratelimit';
if (!is_dir($dir)) @mkdir($dir, 0700, true);
$key  = hash('sha256', ($_SERVER['REMOTE_ADDR'] ?? 'unknown') . '|' . __DIR__);
$file = $dir . '/' . $key;
$now  = time();
$hits = [];
if (is_file($file)) {
    $hits = array_filter(
        array_map('intval', explode(',', (string) @file_get_contents($file))),
        fn ($t) => $t > $now - $config['rate_limit_window']
    );
}
if (count($hits) >= $config['rate_limit_max']) {
    respond(false, 'You have sent several enquiries recently. Please try again later, or email info@prosolve.co.uk.');
}
$hits[] = $now;
@file_put_contents($file, implode(',', $hits), LOCK_EX);
// Remove expired rate-limit records (the privacy notice says these are short-lived).
foreach (glob($dir . '/*') ?: [] as $f) {
    if (@filemtime($f) < $now - $config['rate_limit_window']) @unlink($f);
}

// --- Compose and send ---
$typeLabel = $types[$type];
$subject   = sprintf('%s %s from %s%s', $config['subject_prefix'], $typeLabel, $name, $org !== '' ? " ($org)" : '');

$body = implode("\n", [
    $typeLabel . ' from the Prosolve Software website',
    str_repeat('-', 50),
    'Name:          ' . $name,
    'Organisation:  ' . ($org !== '' ? $org : '(not given)'),
    'Email:         ' . $email,
    'Phone:         ' . ($phone !== '' ? $phone : '(not given)'),
    'Enquiry type:  ' . $typeLabel,
    'Sent:          ' . date('D j M Y H:i T'),
    str_repeat('-', 50),
    '',
    $message,
    '',
    str_repeat('-', 50),
    'Reply to this email to respond directly to ' . $name . '.',
]);

$sendFailed = 'Sorry, your message could not be sent. Please try again, or email info@prosolve.co.uk.';

// SMTP credentials are in a file created once on the server (see README), never in the deploy package.
$smtp = null;
foreach ($config['smtp_config_files'] as $path) {
    if (@is_readable($path)) {
        $smtp = require $path;
        break;
    }
}
if (!is_array($smtp) || empty($smtp['password']) || strncmp((string) $smtp['password'], 'PASTE-', 6) === 0) {
    error_log('Prosolve contact form: SMTP settings file missing, unreadable or has no password. Looked in: '
        . implode(', ', $config['smtp_config_files']));
    respond(false, $sendFailed);
}

$mail = new PHPMailer(true);
try {
    $mail->isSMTP();
    $mail->Host       = (string) $smtp['host'];
    $mail->Port       = (int) $smtp['port'];
    $mail->SMTPSecure = ($smtp['encryption'] ?? 'ssl') === 'tls' ? PHPMailer::ENCRYPTION_STARTTLS : PHPMailer::ENCRYPTION_SMTPS;
    $mail->SMTPAuth   = true;
    $mail->Username   = (string) $smtp['username'];
    $mail->Password   = (string) $smtp['password'];
    $mail->Timeout    = 20;
    // SMTPOptions is left empty, so PHP verifies the server's TLS certificate and host name.

    $mail->CharSet = PHPMailer::CHARSET_UTF8;
    $mail->XMailer = 'Prosolve website';
    // From is always the mailbox that logs in, whichever settings file was found; also sets the envelope sender.
    $mail->setFrom((string) $smtp['username'], $config['from_name']);
    $mail->addAddress($config['recipient']);
    // PHPMailer validates the address and encodes the name, so neither can inject headers.
    $mail->addReplyTo($email, $name);
    $mail->Subject = $subject;
    $mail->Body    = $body;

    $mail->send();
} catch (MailerException $e) {
    // ErrorInfo describes the SMTP failure (connection, TLS, authentication) without the password.
    error_log('Prosolve contact form: SMTP send failed for enquiry from ' . $email . ': ' . $mail->ErrorInfo);
    respond(false, $sendFailed);
}

respond(true);
