# Runs inside a disposable offline X11 container with a fresh /tmp.
test ! -e /dev/fuse
/CIC.AppImage --self-test
test -s cic-demo.png

# --self-test hides its window. Also exercise the normal launcher and make
# the running desktop export a frame in response to a keyboard shortcut.
/CIC.AppImage &
app=$!
window=$(xdotool search --sync --onlyvisible --name '^Chavder CIC$' | head -1)
xdotool windowfocus --sync "$window"
xdotool key Down ctrl+s
until test -s CIC-*.png; do
    kill -0 "$app"
    sleep 0.1
done
kill -TERM "$(xdotool getwindowpid "$window")"
wait "$app"
echo "Visible Chavder CIC window and keyboard capture passed."
