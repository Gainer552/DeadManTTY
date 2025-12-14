DeadManTTY

DeadManTTY is a user-space, artifact-based tripwire for Linux systems.
It is designed to detect when a computer wakes from sleep and when a user
session is interacted with (login, logout, unlock), even on modern desktop
environments like GNOME that obscure or reorder traditional login events.

Instead of relying on logs, PAM hooks, or desktop-specific APIs, DeadManTTY
monitors low-level system artifacts that must change when sessions are
created, refreshed, or reattached. This makes it resilient against common
logging blind spots and desktop abstraction layers.

DeadManTTY focuses on *negative space*: what the system must do, not what it
claims happened.

What DeadManTTY Detects

DeadManTTY classifies events into four semantic categories:

- WAKE
  The system resumed from suspend or sleep. Detected via uptime discontinuity
  correlated with session artifact rewrites.

- LOGIN
  A new user session was created. Detected via an increase in active session
  identifiers.

- LOGOUT
  A user session was removed. Detected via a decrease in active session
  identifiers.

- UNLOCK
  An existing session was refreshed without a new session being created.
  This typically corresponds to screen unlocks or session reattachment after
  resume.

Each human action may cause multiple filesystem mutations internally.
DeadManTTY coalesces these bursts into a single meaningful event.

How It Works

DeadManTTY uses inotify to watch the following system artifacts:

- /var/run/utmp
- /run/systemd/sessions/

These locations are rewritten by systemd-logind and the kernel whenever
sessions are created, refreshed, or destroyed.

On each artifact change, DeadManTTY:

1. Captures current system uptime.
2. Captures the current set of active session IDs.
3. Compares the current state to the previous state.
4. Classifies the change as WAKE, LOGIN, LOGOUT, or UNLOCK.
5. Suppresses duplicate events occurring within a short time window.
6. Logs the result in a structured, human-readable table.

This approach is desktop-agnostic and works even when higher-level tools
(such as who, last, or loginctl hooks) are unreliable.

Dependencies

DeadManTTY requires the following dependency:

- inotifywait (from the inotify-tools package)

On Arch Linux, install it with:

    sudo pacman -S inotify-tools

No other external dependencies are required beyond standard GNU/Linux tools.

Usage

1. Make the script executable: chmod +x deadmantty.sh

2. Run the script as your normal user (not with sudo): ./deadmantty.sh

3. Leave it running in a terminal or TTY.

4. Suspend the system, wake it, lock/unlock the screen, or log in/out.

5. Observe real-time, color-coded output in the terminal.

6. Review the timestamped log file created in the current working directory:

    deadmantty_YYYY-MM-DD_HH-MM-SS.txt

Each log file contains a structured table suitable for later forensic review.

Log Files

- Log files are created in the current working directory.
- Each log file name includes a timestamp to prevent overwriting.
- Logs are append-only by design.

For additional protection, you may optionally make log files append-only
using filesystem attributes:

    sudo chattr +a deadmantty_*.txt

This prevents modification or truncation of existing entries.

Limitations

DeadManTTY is a tripwire, not a full intrusion prevention system.

It does not protect against:
- Full system reboots.
- Physical disk removal.
- Root-level attackers intentionally disabling the tool.
- Booting from external media.

It is designed to answer a narrow but important question:

"Did this machine wake or was my session touched while I was away?"

Legal Disclaimer

DeadManTTY is provided "AS IS", without warranty of any kind, express or
implied. The author(s) assume no responsibility or liability for any damage,
data loss, system instability, or legal consequences resulting from the use,
misuse, or inability to use this software.

This tool is intended for defensive, educational, and personal security
monitoring purposes only. You are solely responsible for ensuring that your
use of this software complies with all applicable laws, policies, and
regulations in your jurisdiction.

By using DeadManTTY, you agree that you understand these risks and accept
full responsibility for its operation.