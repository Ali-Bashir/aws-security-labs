# AWS Security Labs

Hands-on, reproducible labs that accompany my AWS security articles. Each folder is self-contained: a CloudFormation template, scripts, a README with prerequisites, expected cost, how to run it and how to clean up.

**Sandbox accounts only.** These labs create real AWS resources that cost money and some are deliberately permissive for testing. Use an isolated account and delete the stack when you finish.

| Lab | What it tests | Article |
|---|---|---|
| [sts-scoped-credentials-escape-tests](sts-scoped-credentials-escape-tests/) | What an STS `GetScopedCredentials` session can and cannot do, including the case where `sts:AssumeRole` lets it escape | Link to be added |
| [waf-count-to-block](https://github.com/Ali-Bashir/aws-waf-count-to-block-lab) | Moving AWS WAF managed rules from Count to Block (separate repository) | Link to be added |

## Author

Ali Bashir, AWS Community Builder (Security). Opinions here are my own and are not official AWS guidance.

## Licence

MIT, see [LICENSE](LICENSE).
