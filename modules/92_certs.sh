# shellcheck shell=bash
mod_certs() {
    local f end n=0 st
    have openssl || { add SKIP certs.local "$(t Certificates Certificats)" "openssl $(t missing absent)"; return; }
    # CERT_PATHS holds glob patterns: unquoted expansion is intentional.
    for f in $CERT_PATHS; do
        [[ -r $f ]] || continue
        end=$(openssl x509 -enddate -noout -in "$f" 2>/dev/null) || continue
        (( n += 1 ))
        if ! openssl x509 -checkend $(( CERT_CRIT_DAYS * 86400 )) -noout -in "$f" >/dev/null 2>&1; then st=CRIT
        elif ! openssl x509 -checkend $(( CERT_WARN_DAYS * 86400 )) -noout -in "$f" >/dev/null 2>&1; then st=WARN
        else st=OK; fi
        add "$st" "certs.$f" "$(t Expires Expire) ${f%/*}" "${end#notAfter=}" "$f" "certbot renew"
    done
    (( n )) || add INFO certs.local "$(t Certificates Certificats)" "$(t "none found (set CERT_PATHS)" "aucun trouvé (configurez CERT_PATHS)")"
}
