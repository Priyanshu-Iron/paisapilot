# Security policy

PaisaPilot is a developer beta for fictional test data. The latest published beta (currently v0.4.4) and the current `main` branch are the focus of best-effort security maintenance; older builds are not supported. This is not a production financial service, and no guaranteed response or remediation timeline is promised.

## Report a vulnerability privately

Use GitHub's [private vulnerability report form](https://github.com/Priyanshu-Iron/paisapilot/security/advisories/new). Please do not open a public issue with a vulnerability, exploit, exposed credential, or real transaction data. Include the affected version/platform, a minimal fictional reproduction, impact, and suggested mitigation if available. Do not test on anyone else's device or account.

The maintainer will review reports as capacity allows. Please allow time for assessment and remediation before public disclosure. Do not include actual payment identifiers, authentication credentials, private notifications, or bank records in reports. If a secret is exposed, rotate it rather than waiting for a response.

## Project boundaries

- Raw notification text and the private ledger stay on the device. The beta has internet permission. It offers a free trial through `https://paisapilot-gateway.onrender.com` or a person's own Sarvam key, and stays offline until they choose one. Words and choices from fixed lists, rounded shares of spending by category, screenshots, PDFs, recordings, the list that is read back, and the details of payments that may be the same can be sent, each only after the person sees and approves it. The text of payment alerts, CSV and Excel statements and their passwords are never sent. The gateway's host can see IP addresses. Going offline keeps any key, trial pass or access code in the phone's secure storage. **Erase everything** deletes both credential slots, including those unused by the current build. A person's own key is sent only to `api.sarvam.ai`, never to the gateway. The gateway stores usage counters and hashes of trial passes, and no request content. Without a code, a visitor to `/live/` can only name one of the made-up samples in the gateway, never send a file. The public web demo uses fictional fixtures only. Its voice samples are bundled recordings, and it has no microphone or upload access.
- No SMS reading, bank logins, centralized personal-data database, or required cloud account.
- Download signed Android releases only from the [official release page](https://github.com/Priyanshu-Iron/paisapilot/releases) and verify the published SHA-256 checksum.
