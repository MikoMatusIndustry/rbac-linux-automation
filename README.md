# RBAC Linux Automation

**Project:** Role-Based Access Control (RBAC) automation for Ubuntu

**Short description**
A simple, idempotent Bash script that provisions system groups (roles), creates users from a CSV, assigns roles (system groups), configures narrow `sudo` permissions via `/etc/sudoers.d/`, generates initial passwords, logs actions, and produces a credentials file for administrators. Designed for testing/learning IAM concepts on Linux.

---

##  Repository layout

```
rbac-linux-automation/
├─ manage_users.sh        # main script (executable)
├─ users.csv              # example CSV input
├─ rbac_report.sh         # small reporting helper
├─ .gitignore
├─ README.md              # this file

```

---

##  Prerequisites (for testing VM)

* Ubuntu 20.04/22.04/24.04 (or similar Debian-based)
* `sudo` privileges to run provisioning
* (optional) `nginx` if you want to test the developer restart rule
* `openssl` recommended (fallback uses `/dev/urandom`)

---

##  Installation / Quick start

1. Clone https://github.com/MikoMatusIndustry/rbac-linux-automation.git:

```bash
git clone https://github.com/MikoMatusIndustry/rbac-linux-automation.git
cd rbac-linux-automation
```

2. Make scripts executable:

```bash
chmod +x manage_users.sh rbac_report.sh
```

3. Edit `users.csv` to add test users (format: `username,role`).

4. Run as root (on a test VM):

```bash
sudo ./manage_users.sh users.csv
```

5. Check results:

* `/var/log/rbac_manage.log` — action log
* `/root/rbac_credentials.txt` — temporarily stored credentials (remove after use)
* `/etc/sudoers.d/99_rbac_*` — role policy snippets

---

## What the script does (features)

* Creates groups for roles if missing: `admin`, `developer`, `support`.
* Adds or updates users from a CSV (create if missing, append to group if present).
* Generates random initial passwords (uses `openssl` when available; fallback to `/dev/urandom`).
* Forces password change at first login (`chage -d 0`).
* Creates narrow `sudo` rules in `/etc/sudoers.d/` (one file per role) and validates them with `visudo -cf`.
* Logs all important actions to `/var/log/rbac_manage.log` with ISO timestamps.
* Appends created credentials to `/root/rbac_credentials.txt` (root-only file) — for admin handover in tests.
* Idempotent: re-running the script won’t duplicate groups or break existing users.

---

##  Security & best practices

* **Do not** use this script on production systems without review.
* The credentials file (`/root/rbac_credentials.txt`) is written for convenience in testing only — remove or secure it after use (prefer vault/secret manager).
* Sudoers snippets are created with `chmod 440` and syntax-checked, but review them manually before deploying in sensitive environments.
* Prefer `NOPASSWD:` only when necessary and keep commands as narrow as possible.

---

## Example `users.csv`

```
alice,admin
bob,developer
carol,support
```

Lines beginning with `#` or empty lines are ignored.

---

## Testing / Validation steps

1. Run script on an isolated VM: `sudo ./manage_users.sh users.csv`.
2. Verify groups with `getent group admin developer support`.
3. Check `sudo -l` as each created user to see allowed commands.
4. Log in as a created user (`sudo -i -u bob`) and attempt allowed and forbidden actions.
5. Clean up test accounts after validation.


---

## GitHub / CV blurb (short)

**Linux RBAC Automation** — Bash script to automate provisioning of system roles and users, with narrow sudo policies, password provisioning and logging. Technologies: Bash, Linux, sudoers, systemd, idempotent provisioning.

---

## Contributing

Pull requests welcome. For any real deployment, add tests and replace plaintext credential handling with a secrets manager.
