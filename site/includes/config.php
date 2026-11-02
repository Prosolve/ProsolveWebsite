<?php
// Contact form settings. This folder is blocked from web access by includes/.htaccess.
// No passwords belong here: this file is part of the deploy package.

return [
    // Where enquiries are delivered.
    'recipient'      => 'info@prosolve.co.uk',

    // Display name on enquiry emails. The From address is always the SMTP mailbox itself.
    'from_name'      => 'Prosolve Software website',

    'subject_prefix' => '[prosolve.co.uk]',

    // SMTP server and mailbox password, in a file created once on the server (see README).
    // The first readable file is used:
    //  1. a dedicated Prosolve mailbox file, next to this site's public_html;
    //  2. the RevUp Blaze website's existing file (noreply@revup.co.uk), so no setup is needed
    //     when both sites are on the same Hostinger account;
    //  3. a fallback inside this protected folder that deployments never overwrite.
    'smtp_config_files' => [
        dirname(__DIR__, 2) . '/private/prosolve-smtp.php',
        dirname(__DIR__, 3) . '/revup.co.uk/private/revup-smtp.php',
        __DIR__ . '/smtp-config.php',
    ],

    // Abuse protection: maximum submissions per visitor (by hashed IP address) per window.
    'rate_limit_max'    => 5,
    'rate_limit_window' => 3600, // seconds

    // Forms submitted faster than this after the page loaded are treated as bots.
    'min_seconds_to_submit' => 3,
];
