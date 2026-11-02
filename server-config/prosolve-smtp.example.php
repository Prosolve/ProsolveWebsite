<?php
// OPTIONAL SMTP settings for the prosolve.co.uk enquiry form. See README.md, "Enquiry form".
// Not needed: the form reuses the RevUp website's noreply@revup.co.uk settings automatically.
// prosolve.co.uk email is Microsoft 365, so a Prosolve sender would mean Microsoft 365 SMTP
// (smtp.office365.com, port 587, 'tls'), which Microsoft is phasing out for password sign-in.
// If ever used: copy to prosolve-smtp.php OUTSIDE the project folder, add the password, upload to
// domains/prosolve.co.uk/private/ on the server, then delete your local copy.
return [
    'host'       => 'smtp.office365.com',
    'port'       => 587,
    'encryption' => 'tls',   // 'ssl' for port 465; 'tls' for port 587
    'username'   => 'noreply@prosolve.co.uk',
    'password'   => 'PASTE-MAILBOX-PASSWORD-HERE',
];
