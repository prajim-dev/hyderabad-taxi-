# Security

Hyderabad Taxi is an offline single-player game with no accounts or servers. The most likely issues are in the build pipeline (GitHub Actions) or in files the game loads, such as save files.

If you find something, please **do not open a public issue**. Use GitHub's private reporting instead: **Security → Report a vulnerability** on this repository. We aim to reply within a week.

Never commit signing keys or keystores. Android release keys live only in repository secrets, which pull requests from forks cannot read.
