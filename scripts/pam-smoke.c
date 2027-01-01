#include <security/pam_appl.h>
#include <stdlib.h>
#include <string.h>
#include <stdio.h>

static int conversation(int n, const struct pam_message **msg,
                        struct pam_response **out, void *data) {
    struct pam_response *r = calloc(n, sizeof(*r));
    if (!r) return PAM_BUF_ERR;
    for (int i = 0; i < n; i++) {
        if (msg[i]->msg_style == PAM_PROMPT_ECHO_OFF)
            r[i].resp = strdup(data);
        else if (msg[i]->msg_style == PAM_PROMPT_ECHO_ON)
            r[i].resp = strdup("cdawg-test");
        else if (msg[i]->msg_style != PAM_TEXT_INFO && msg[i]->msg_style != PAM_ERROR_MSG) {
            for (int j = 0; j < i; j++) free(r[j].resp);
            free(r);
            return PAM_CONV_ERR;
        }
    }
    *out = r;
    return PAM_SUCCESS;
}
static int check(const char *password, int expected) {
    pam_handle_t *p = NULL;
    struct pam_conv conv = {conversation, (void *)password};
    int rc = pam_start("login", "cdawg-test", &conv, &p);
    if (rc != PAM_SUCCESS) return 1;
    rc = pam_authenticate(p, 0);
    int ok = rc == expected;
    if (ok && expected == PAM_SUCCESS) ok = pam_acct_mgmt(p, 0) == PAM_SUCCESS;
    pam_end(p, rc);
    return !ok;
}
int main(void) {
    if (check("CI-only-test-password", PAM_SUCCESS) ||
        check("incorrect-test-password", PAM_AUTH_ERR)) return 1;
    puts("CDAWG_PAM_LOGIN_OK");
    return 0;
}
