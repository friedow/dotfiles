{ ... }:
{
  perSystem =
    { pkgs, self', ... }:
    let
      quickshell = "${self'.packages.quickshell}/bin/quickshell";

      # the agent's config with the files of ./tests next to it, so that they can use its components
      testConfig = pkgs.runCommand "polkit-agent-test-config" { } ''
        cp -r ${./src} $out
        chmod u+w $out
        cp ${./tests}/* $out/
      '';

      # runs quickshell without a display, with the font of the screenshots
      headless = ''
        export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
        export FONTCONFIG_FILE=${pkgs.makeFontsConf { fontDirectories = [ pkgs.source-sans ]; }}
        export HOME=$TMPDIR/home XDG_RUNTIME_DIR=$TMPDIR/runtime
        mkdir -p $HOME
        mkdir -m 700 $XDG_RUNTIME_DIR
      '';

      # stands in for sudo and pkexec in the tests: it only waits, so its command line can be anything
      pause = pkgs.writeCBin "pause" ''
        #include <unistd.h>
        int main(void) { for (;;) pause(); }
      '';
    in
    {
      packages.polkit-agent = pkgs.writeShellApplication {
        name = "polkit-agent";
        text = ''
          exec ${quickshell} --path ${./src} "$@"
        '';
      };

      # the screenshots of the README, update them with `install -m 644 result/* packages/polkit-agent/screenshots/`
      packages.polkit-agent-screenshots =
        pkgs.runCommand "polkit-agent-screenshots"
          {
            REQUESTER_ICON = "${pkgs.kitty}/share/icons/hicolor/256x256/apps/kitty.png";
          }
          ''
            ${headless}
            # twice the size, for high resolution screens
            export QT_SCALE_FACTOR=2
            mkdir $out
            for state in password touch failed; do
              for theme in light dark; do
                SCREENSHOT_STATE=$state SCREENSHOT_THEME=$theme SCREENSHOT_OUT=$out/$state-$theme.png \
                  timeout 60 ${quickshell} --path ${testConfig}/screenshots.qml
                test -f $out/$state-$theme.png
              done
            done
          '';

      # fails when the screenshots of the README are out of date, also after updates of Qt or the font
      checks.polkit-agent-screenshots = pkgs.runCommand "polkit-agent-screenshots-up-to-date" { } ''
        if ! diff --recursive --brief ${self'.packages.polkit-agent-screenshots} ${./screenshots}; then
          echo "The screenshots are out of date, update them with:"
          echo "  nix build .#polkit-agent-screenshots"
          echo "  install -m 644 result/* packages/polkit-agent/screenshots/"
          exit 1
        fi
        touch $out
      '';

      checks.polkit-agent-tests =
        pkgs.runCommand "polkit-agent-tests" { nativeBuildInputs = [ pause ]; }
          ''
            ${headless}
            cd $TMPDIR

            # RequesterLookupTests look up a terminal with a desktop entry, which runs a shell, which runs sudo and pkexec
            export XDG_DATA_DIRS=$TMPDIR/data XDG_DATA_HOME=$TMPDIR/data-home TERMINAL_ICON=$TMPDIR/fake-terminal.png
            mkdir -p $XDG_DATA_DIRS/applications
            cat > $XDG_DATA_DIRS/applications/fake-terminal.desktop <<EOF
            [Desktop Entry]
            Type=Application
            Name=Fake Terminal
            Exec=fake-terminal
            Icon=$TERMINAL_ICON
            EOF

            # /proc/<pid>/stat puts the command name, the name of the executable, in parentheses
            ln -s ${pause}/bin/pause 'sudo) (x'
            cat > shell.sh <<'EOF'
            echo $$ > shell.pid
            (exec -a sudo './sudo) (x' -u bob nixos-rebuild switch) &
            echo $! > sudo.pid
            (exec -a pkexec pause --user alice ls -l) &
            echo $! > pkexec.pid
            wait
            EOF
            (exec -a fake-terminal bash -c 'bash shell.sh; wait') &
            export TERMINAL_PID=$!

            # waits until the process in $1.pid runs the program $2
            wait_for() {
              until [ -s $1.pid ] && grep -qa "^$2" /proc/$(< $1.pid)/cmdline; do
                sleep 0.1
              done
            }
            wait_for sudo sudo
            wait_for pkexec pkexec
            export SHELL_PID=$(< shell.pid) SUDO_PID=$(< sudo.pid) PKEXEC_PID=$(< pkexec.pid)
            export GONE_PID=$(bash -c 'echo $$')

            timeout 60 ${quickshell} --path ${testConfig}/tests.qml
            kill $SUDO_PID $PKEXEC_PID
            touch $out
          '';
    };
}
