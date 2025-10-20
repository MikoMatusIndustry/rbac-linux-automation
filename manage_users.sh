#!/usr/bin/env bash 

# manage_users.sh
# 




set -euo pipefail
IFS=$'\n'

if [[ $EUID -ne 0 ]]; then
 echo "This script must be run as root. Use sudo."
 exit 2
fi 

USERS_CSV=${1:-}
if [[ -z "$USERS_CSV" || ! -f "$USERS_CSV" ]]; then
 echo "Usage: sudo $0 users.csv"
 exit 2 
fi 


LOG="/var/log/rbac_manage.log"
mkdir -p "$(dirname "$LOG")"
touch "$LOG"
chmod 640 "$LOG"



# Valid roles (system groups)

ROLES=("admin" "developer" "support")

# Create groups if missing 

for r in "${ROLES[@]}"; do
 if ! getent group "$r" >/dev/null; then
 groupadd "$r"
 echo "$(date -Iseconds) INFO: Created group $r" | tee -a "$LOG"
 fi
done 

# Ensure sudoers snippets exist (create sensible if not present)

create_sudoers() {
 # admin: full sudo without passwd
 ADMIN_FILE="/etc/sudoers.d/99_rbac_admin"
 if [[ ! -f "$ADMIN_FILE" ]]; then 
 	echo "%admin ALL=(ALL) NOPASSWD:ALL" > "$ADMIN_FILE"
	chmod 440 "$ADMIN_FILE"
	visudo -cf "$ADMIN_FILE" >/dev/null 2>&1 || { echo "Sudoers syntax error for $ADMIN_FILE"; exit 1; }
	echo "$(date -Iseconds) INFO: Created sudoers for admin" | tee -a "$LOG"
 fi

 # developer: allow restar of nginx 
 DEVELOPER_FILE="/etc/sudoers.d/99_rbac_developer"
 if [[ ! -f "$DEVELOPER_FILE" ]]; then
	echo "%developer ALL=NOPASSWD: /bin/systemctl restart nginx" > "$DEVELOPER_FILE"
	chmod 440 "$DEVELOPER_FILE"
	visudo -cf "$DEVELOPER_FILE" >/dev/null 2>&1 || { echo "Sudoers syntax error for $DEVELOPER_FILE"; exit 1; }
	echo "$(date -Iseconds) INFO: Created sudoers for developer (nginx restart)" | tee -a "$LOG"
 fi


 # support: allow journalctl read only

 SUPPORT_FILE="/etc/sudoers.d/99_rbac_support"
 if [[ ! -f "$SUPPORT_FILE" ]]; then
	echo "%support ALL=NOPASSWD: /bin/journalctl" > "$SUPPORT_FILE"
	chmod 440 "$SUPPORT_FILE"
	visudo -cf "$SUPPORT_FILE" >/dev/null 2>&1 || { echo "Sudoers syntax error for $SUPPORT_FILE"; exit 1; }
	echo "$(date -Iseconds) INFO: Created sudoers for support (journalctl)" | tee -a "$LOG"
 fi
}
create_sudoers
	
 # Function to generate a reasonable random passwords

gen_pass() {
 # fallback if openssl is missing
 if command -v openssl >/dev/null 2>&1; then
 	openssl rand -base64 12 
 else
	head /dev/urandom | tr -dc 'A-Za-z0-9_@%+=' | head -c 12 || echo "ChangeMe123!"
 fi
}


# Process CSV (skip header if header present)
# Expectd CSV format: username,role

echo "$(date -Iseconds) INFO: Starting processing of $USERS_CSV" | tee -a "$LOG"
while IFS=',' read -r username role; do 
	# trim whitespace
	username=$(echo "$username" | tr -d '[:space:]')
	role=$(echo "$role" | tr -d '[:space:]')

	# skip empty lines or comments
	[[ -z "$username" || "$username" =~ ^# ]] && continue
	
	#validate role
	role_ok=false
	for r in "${ROLES[@]}"; do
		if [[ "$r" == "$role" ]]; then role_ok=true; break; fi
	done
	if [[ "$role_ok" == false ]]; then
		echo "$(date -Iseconds) WARN: Invalid role '$role' for user '$username' - skipping" | tee -a "$LOG"
		continue
	fi
	
	if id "$username" &>/dev/null; then
 		# user exists -> ensure in group
		usermod -aG "$role" "$username"
		echo "$(date -Iseconds) INFO: Existing user '$username' added to group '$role'" | tee -a "$LOG"
	else
		# ccreate user with home and default shell
		useradd -m -s /bin/bash -G "$role" "$username"
		# gen passwd and apply
		PASS=$(gen_pass)
		echo "${username}:${PASS}" | chpasswd
		# force password change at forst login
		chage -d 0 "$username"
		echo "$(date -Iseconds) INFO: Created user '$username' with role '$role' (password set, user must change on first login)" | tee -a "$LOG"

		# optionally output password (securely) - here we append to /root/rbac_credential.txt
		CRED_FILE="/root/rbac_credentials.txt"
		touch "$CRED_FILE"
		chmod 600 "$CRED_FILE"
		echo "$username,$PASS,$role" >> "$CRED_FILE"
		echo "$(date -Iseconds) INFO: Stored credentials for $username in $CRED_FILE (owner root only)" | tee -a "$LOG"
	fi
done < "$USERS_CSV"

# simple sumarry
echo ""
echo "Logs: $LOG"
echo "Credentials (root only): /root/rbac_credentials.txt (if new user created)"


