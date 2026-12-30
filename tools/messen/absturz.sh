#!/bin/bash
# Aufpasser für seltene Abstürze (braucht gdb): GODOT_PATH="$PWD/tools/messen/absturz.sh" tools/schauen.sh <name> tools/messen/dorf.gd 9000
# Bricht das Spiel ab, steht danach jeder Faden mit seinem Aufrufweg im Protokoll, ab der Zeile „=== ABSTURZ“. Folgt dort nur „No threads.“, ging alles gut.
exec gdb -q -batch -return-child-result -ex "set pagination off" -ex "set print thread-events off" -ex "set confirm off" -ex "handle SIGPIPE SIGUSR1 SIGUSR2 nostop noprint pass" -ex run \
 -ex 'printf "\n=== ABSTURZ\n"' -ex "info threads" -ex "thread apply all bt 30" --args "${GODOT:-/opt/godot/godot}" --disable-crash-handler "$@"
