#!/bin/sh

# Syncs a user's full home directory from a remote server onto this machine.
#
# Usage: sync-profile.sh --source-user USER --source-server HOST [--dest-user USER]

set -e

DEST_USER=$(whoami)
SOURCE_USER=""
SOURCE_SERVER=""

usage() {
    echo "Usage: $0 --source-user USER --source-server HOST [--dest-user USER]" >&2
    exit 1
}

while [ $# -gt 0 ]; do
    [ $# -lt 2 ] && usage
    case "$1" in
        --source-user)
            SOURCE_USER="$2"
            shift 2
            ;;
        --source-server)
            SOURCE_SERVER="$2"
            shift 2
            ;;
        --dest-user)
            DEST_USER="$2"
            shift 2
            ;;
        *)
            usage
            ;;
    esac
done

[ -z "$SOURCE_USER" ] && usage
[ -z "$SOURCE_SERVER" ] && usage

DEST_HOME=$(getent passwd "$DEST_USER" | cut -d: -f6)
if [ -z "$DEST_HOME" ]; then
    echo "No local user '$DEST_USER' found." >&2
    exit 1
fi

DEST_GROUP=$(id -gn "$DEST_USER")

echo "Syncing ${SOURCE_USER}@${SOURCE_SERVER}:~ -> ${DEST_HOME} (as ${DEST_USER})"

# rsync needs root to write any user's home, but ssh has to run as the invoking
# user to find their keys, agent, config and known hosts.
SSH_CMD="setpriv --reuid=$(id -u) --regid=$(id -g) --init-groups env 'HOME=${HOME}' 'SSH_AUTH_SOCK=${SSH_AUTH_SOCK:-}' ssh"

# --chown sets ownership as each file is written, so even an interrupted sync
# doesn't leave files owned by the source account's uid/gid. The remote path is
# relative to the login directory, which isn't always /home/USER.
STATUS=0
sudo rsync -a --info=progress2 \
    --chown="${DEST_USER}:${DEST_GROUP}" \
    -e "$SSH_CMD" \
    "${SOURCE_USER}@${SOURCE_SERVER}:./" \
    "${DEST_HOME}/" || STATUS=$?

case "$STATUS" in
    0) ;;
    # 23: some files couldn't be copied; 24: some vanished during the copy.
    # Both are normal for a home directory in use, and the rest was synced.
    23|24)
        echo "warning: some files were not synced (rsync code $STATUS); see above" >&2
        ;;
    *)
        echo "error: sync failed (rsync code $STATUS)" >&2
        exit "$STATUS"
        ;;
esac
