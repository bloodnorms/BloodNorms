# ✍️ Developer Certificate of Origin (DCO 1.1)

To ensure clean intellectual-property provenance and give organizations, hospitals, and governments confidence adopting **BloodNorms**, every contributor agrees to the **Developer Certificate of Origin (`DCO-1.1`)** principles when submitting commits or pull requests.

---

## Certification Commitments

By contributing code, SQL migrations, documentation, translations, or Voice/WhatsApp prompts to **BloodNorms**, you certify that:

1. **Original Creation:** The contribution was created in whole or in part by you and you have the legal right to submit it under BloodNorms' open-source licenses ([`LICENSE`](LICENSE), [`LICENSING.md`](LICENSING.md): `MIT OR Apache-2.0` for code/SQL; `CC-BY-4.0` for docs/prompts); **OR**
2. **Permissive Third-Party Work:** The contribution is based upon previous work covered under an appropriate open-source license compatible with BloodNorms (`MIT`, `Apache-2.0`, `BSD-3-Clause`, or `CC-BY-4.0`), and you have clearly identified the upstream license and attribution in [`THIRD_PARTY_LICENSES.md`](THIRD_PARTY_LICENSES.md); **OR**
3. **Authorized Pass-Through:** The contribution was provided directly to you by someone who certified **(1)** or **(2)** above and you have not altered its licensing notices.
4. **Public & Permanent Record:** You understand that this project and your contribution are public and that a permanent public record of your Git authorship/sign-off is redistributed alongside the software.
5. **No Undisclosed Confidential / Proprietary / Patient Data:** The contribution contains zero employer trade secrets, zero real credentials (`.env`), and zero unconsented patient or donor PII.

---

## How to Sign Off Commits (`-s`)

Include a `Signed-off-by` trailer using your real name or recognized contributor handle and reachable email address:

```powershell
git commit -s -m "fix(voice-ai): improve Telugu location prompt pacing"
```

This automatically appends:
```text
Signed-off-by: Your Name <you@example.com>
```

Contributors opening PRs via GitHub's web editor confirm DCO compliance by checking the DCO box inside [`.github/PULL_REQUEST_TEMPLATE.md`](.github/PULL_REQUEST_TEMPLATE.md).
