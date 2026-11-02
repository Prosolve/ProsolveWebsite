/* Prosolve Software website: small progressive enhancements. Every page works without this file. */
(function () {
    'use strict';

    var doc = document.documentElement;
    doc.classList.remove('no-js');
    doc.classList.add('js');

    var params = new URLSearchParams(window.location.search);

    /* ---------- Mobile navigation ---------- */
    var toggle = document.querySelector('.nav-toggle');
    var nav = document.getElementById('site-nav');
    if (toggle && nav) {
        toggle.addEventListener('click', function () {
            var open = nav.classList.toggle('open');
            toggle.setAttribute('aria-expanded', open ? 'true' : 'false');
        });
        document.addEventListener('keydown', function (e) {
            if (e.key === 'Escape' && nav.classList.contains('open')) {
                nav.classList.remove('open');
                toggle.setAttribute('aria-expanded', 'false');
                toggle.focus();
            }
        });
    }

    /* ---------- Footer year ---------- */
    document.querySelectorAll('[data-year]').forEach(function (el) { el.textContent = new Date().getFullYear(); });

    /* ---------- Contact form ---------- */
    var form = document.getElementById('enquiry-form');
    if (!form) return;

    var alertOk = document.getElementById('form-success');
    var alertErr = document.getElementById('form-error');
    var alertErrText = alertErr.querySelector('p');
    var submitBtn = form.querySelector('button[type="submit"]');
    form.setAttribute('novalidate', '');
    form.elements.started.value = String(Date.now());

    // Preselect the enquiry type from links such as contact.html?type=openinsight.
    var types = ['project', 'openinsight', 'support', 'general'];
    if (types.indexOf(params.get('type')) !== -1) form.elements.enquiry_type.value = params.get('type');

    // Result of a non-JavaScript submission that redirected back here.
    if (params.get('status') === 'sent') alertOk.hidden = false;
    if (params.get('status') === 'error') alertErr.hidden = false;

    if (window.location.protocol === 'file:') {
        document.getElementById('form-local').hidden = false;
    }

    var checks = {
        name: function (v) { return v ? '' : 'Please enter your name.'; },
        email: function (v) {
            if (!v) return 'Please enter your email address.';
            return /^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/.test(v) ? '' : 'Please enter a valid email address, for example name@company.co.uk.';
        },
        phone: function (v) { return !v || /^[0-9 +()\-]{6,30}$/.test(v) ? '' : 'Please enter a valid phone number, or leave this blank.'; },
        message: function (v) { return v ? '' : 'Please tell us a little about what you need.'; }
    };

    var setError = function (name, msg) {
        var field = form.querySelector('[data-field="' + name + '"]');
        if (!field) return;
        var input = form.elements[name];
        field.classList.toggle('invalid', !!msg);
        field.querySelector('.error').textContent = msg;
        input.setAttribute('aria-invalid', msg ? 'true' : 'false');
    };

    var validate = function () {
        var first = null;
        Object.keys(checks).forEach(function (name) {
            var msg = checks[name](form.elements[name].value.trim());
            setError(name, msg);
            if (msg && !first) first = form.elements[name];
        });
        return first;
    };

    Object.keys(checks).forEach(function (name) {
        form.elements[name].addEventListener('blur', function () {
            if (this.value.trim() || this.getAttribute('aria-invalid') === 'true') setError(name, checks[name](this.value.trim()));
        });
    });

    form.addEventListener('submit', function (e) {
        e.preventDefault();
        alertOk.hidden = true;
        alertErr.hidden = true;

        var firstInvalid = validate();
        if (firstInvalid) { firstInvalid.focus(); return; }

        if (window.location.protocol === 'file:') {
            alertErrText.textContent = 'The form can only send once the website is running on the web server. Nothing has been sent.';
            alertErr.hidden = false;
            alertErr.focus();
            return;
        }

        submitBtn.disabled = true;
        submitBtn.textContent = 'Sending…';

        fetch(form.action, {
            method: 'POST',
            body: new FormData(form),
            headers: { 'Accept': 'application/json' }
        })
            .then(function (res) { return res.json().catch(function () { return { ok: false }; }); })
            .then(function (data) {
                if (data && data.ok) {
                    form.reset();
                    form.hidden = true;
                    alertOk.hidden = false;
                    alertOk.focus();
                    return;
                }
                if (data && data.errors) {
                    Object.keys(data.errors).forEach(function (k) { setError(k, data.errors[k]); });
                }
                alertErrText.textContent = (data && data.message) ||
                    'Sorry, your message could not be sent. Please try again, or email info@prosolve.co.uk.';
                alertErr.hidden = false;
                alertErr.focus();
            })
            .catch(function () {
                alertErrText.textContent = 'Sorry, your message could not be sent because of a connection problem. Please try again, or email info@prosolve.co.uk.';
                alertErr.hidden = false;
                alertErr.focus();
            })
            .then(function () {
                submitBtn.disabled = false;
                submitBtn.textContent = 'Send enquiry';
            });
    });
})();
