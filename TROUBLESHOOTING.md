# May~be — Troubleshooting Guide for Development Workflow Errors

## 1. Android/Flutter Errors

### 1.1 `keystore2` Errors (`ErrorCode(-100)`)

#### What is this?
The `keystore2` service errors appear in Android system logs and are related to the Android Keystore subsystem, which manages cryptographic keys and biometric authentication. These errors are typically **system-level warnings** and do not indicate app crashes.

#### Common Causes:
1. Biometric authentication attempts failing or timing out
2. Fingerprint sensor hardware issues
3. Secure lock screen not configured on device
4. OEM-specific Android security implementations (e.g., OnePlus, Xiaomi)

#### Terminal Commands to Diagnose:
```bash
# Check if device has secure lock screen configured
adb shell getprop ro.secure
adb shell getprop ro.lockscreen

# Check biometric enrollment status
adb shell pm list features | grep biometric

# View keystore errors in detail
adb logcat -d | grep -i "keystore2"

# Check device security settings
adb shell settings list secure | grep -E "lock_screen|biometric"
```

#### Solutions:

**Solution A: Configure Device Lock Screen**
```bash
# If no secure lock screen is set, the device needs one for biometric auth
# This must be done manually on the device:
# Settings → Security → Screen Lock → Pattern/PIN/Password
```

**Solution B: Disable Biometric Auth in App (Development)**
```dart
// In lib/core/auth/biometric_auth.dart
// Temporarily return false to skip biometric checks during development
Future<bool> authenticate() async {
  // Disabled for debugging
  return false;
}
```

**Solution C: Clear Keystore State**
```bash
# Reboot device to reset keystore state
adb reboot

# Or clear app data to reset biometric state
adb shell pm clear com.maybe.app
```

#### Prevention:
- Ensure device has a secure lock screen configured
- Test on devices with working fingerprint sensors
- Add timeout handling for biometric authentication

---

### 1.2 `Fingerprint21` Exceptions (`NoSuchElementException`)

#### What is this?
The `Fingerprint21` service throws `NoSuchElementException` when the fingerprint sensor HAL (Hardware Abstraction Layer) returns empty data. This is an **OEM-specific system issue**, not an app crash.

#### Common Causes:
1. Fingerprint sensor not responding
2. Rapid authentication attempts
3. OnePlus-specific security service bugs
4. Device-specific biometric implementation

#### Terminal Commands to Diagnose:
```bash
# Check fingerprint sensor status
adb shell service list 2>/dev/null | grep fingerprint || echo "Service list not accessible"

# Monitor fingerprint events in real-time
adb logcat | grep -E "Fingerprint|fingerprint"

# Check if device has fingerprint hardware
adb shell pm list features | grep fingerprint

# Count occurrences
adb logcat -d | grep -c "Fingerprint21"
```

#### Solutions:

**Solution A: Restart Biometric Service**
```bash
# Restart the fingerprint service (requires root or system permissions)
adb shell setprop persist.sys.fingerprint.devid -1

# Or simply reboot the device
adb reboot
```

**Solution B: Disable Biometric in Development**
```bash
# Quick workaround - disable biometric auth in app settings
# Navigate to Settings → Account → disable "Biometric Lock"
# Or modify the app to skip biometric checks:
```

```dart
// lib/core/auth/biometric_auth.dart
class BiometricAuth {
  Future<bool> authenticate() async {
    // Skip biometric check during development
    return false;
  }
}
```

**Solution C: Clear Fingerprint Data**
```bash
# Settings → Security → Fingerprints → Remove all fingerprints
# Then re-register fingerprints if needed
```

#### Prevention:
- Add proper error handling in biometric auth flow
- Implement timeout for biometric authentication
- Test on multiple devices to identify OEM-specific issues

---

### 1.3 `adb: no devices/emulators found`

#### What is this?
ADB cannot detect any connected Android device or running emulator. This is a **connectivity issue**, not an app problem.

#### Common Causes:
1. USB debugging not enabled on device
2. USB cable/port issues
3. ADB server not running or stale
4. Wireless ADB connection lost
5. Device authorization not accepted

#### Terminal Commands to Diagnose:
```bash
# Check ADB server status
adb start-server
adb devices

# List all ADB devices (including unauthorized)
adb devices -l

# Check USB devices
lsusb | grep -i "google\|samsung\|oneplus\|xiaomi\|realme"

# Check ADB version
adb version

# Kill and restart ADB server
adb kill-server
adb start-server
adb devices
```

#### Solutions:

**Solution A: Restart ADB Server**
```bash
# Kill existing ADB server
adb kill-server

# Start new server
adb start-server

# Verify devices
adb devices
```

**Solution B: Reconnect USB Device**
```bash
# 1. Unplug USB cable
# 2. Replug USB cable
# 3. On device, accept USB debugging prompt
# 4. Verify connection
adb devices
```

**Solution C: Re-authorize Device**
```bash
# Revoke existing authorizations on device
# Settings → Developer Options → Revoke USB debugging authorizations

# Restart ADB
adb kill-server
adb start-server

# Reconnect device and accept new authorization prompt
adb devices
```

**Solution D: Use WiFi ADB**
```bash
# If USB is not working, connect via WiFi
# First connect via USB and authorize
adb tcpip 5555

# Get device IP address
adb shell ip addr show wlan0 | grep "inet "

# Connect via WiFi
adb connect <device-ip>:5555

# Verify connection
adb devices
```

**Solution E: Install udev Rules (Linux)**
```bash
# Add USB vendor IDs for automatic device recognition
sudo tee /etc/udev/rules.d/51-android.rules << 'EOF'
SUBSYSTEM=="usb", ATTR{idVendor}=="18d1", MODE="0666", GROUP="plugdev"  # Google
SUBSYSTEM=="usb", ATTR{idVendor}=="04e8", MODE="0666", GROUP="plugdev"  # Samsung
SUBSYSTEM=="usb", ATTR{idVendor}=="2c7c", MODE="0666", GROUP="plugdev"  # OnePlus
SUBSYSTEM=="usb", ATTR{idVendor}=="2717", MODE="0666", GROUP="plugdev"  # Xiaomi
SUBSYSTEM=="usb", ATTR{idVendor}=="2207", MODE="0666", GROUP="plugdev"  # Realme
EOF

# Reload udev rules
sudo udevadm control --reload-rules
sudo service udev restart

# Verify
adb devices
```

#### Prevention:
- Keep USB debugging enabled during development
- Use original USB cables
- Add udev rules for Linux systems
- Keep ADB updated

---

## 2. Backend/Database Errors

### 2.1 Prisma Migration Failure (`P1001: Can't reach database server`)

#### What is this?
Prisma cannot connect to the PostgreSQL database at `localhost:5432`. This is a **database connectivity issue**.

#### Common Causes:
1. PostgreSQL service is not running
2. Database not created
3. Wrong connection URL in `.env`
4. PostgreSQL not listening on correct port
5. Firewall blocking connection

#### Terminal Commands to Diagnose:
```bash
# Check PostgreSQL service status
sudo systemctl status postgresql
sudo systemctl is-active postgresql

# Check if PostgreSQL is listening on port 5432
sudo ss -tulpn | grep 5432
sudo netstat -tulpn | grep 5432

# Check PostgreSQL logs
sudo tail -n 50 /var/log/postgresql/*.log

# Test connection manually
psql -U postgres -h localhost -p 5432 -c "SELECT 1"

# Check PostgreSQL configuration
sudo cat /etc/postgresql/*/main/postgresql.conf | grep -E "port|listen_addresses"
```

#### Solutions:

**Solution A: Start PostgreSQL Service**
```bash
# Start PostgreSQL
sudo systemctl start postgresql

# Enable auto-start on boot
sudo systemctl enable postgresql

# Verify it's running
sudo systemctl status postgresql

# Check if port 5432 is listening
sudo ss -tulpn | grep 5432
```

**Solution B: Create Database**
```bash
# Switch to postgres user
sudo -u postgres psql

# Create database
CREATE DATABASE maybe_db;

# Create user if needed
CREATE USER maybe_user WITH PASSWORD 'maybe_password';

# Grant privileges
GRANT ALL PRIVILEGES ON DATABASE maybe_db TO maybe_user;

# Exit
\q
```

**Solution C: Fix `.env` Configuration**
```bash
cd /home/aj/Ashwin200423/project/May~be/backend

# Check current .env file
cat .env

# Update DATABASE_URL to correct format:
# For local PostgreSQL with default settings:
DATABASE_URL="postgresql://postgres:password@localhost:5432/maybe_db"
# Or if using user created above:
DATABASE_URL="postgresql://maybe_user:maybe_password@localhost:5432/maybe_db"

# If PostgreSQL uses peer authentication (default on Linux):
DATABASE_URL="postgresql://postgres@localhost:5432/maybe_db"
```

**Solution D: Configure PostgreSQL Authentication**
```bash
# Edit pg_hba.conf to allow password authentication
sudo nano /etc/postgresql/*/main/pg_hba.conf

# Change this line:
# local   all   postgres   peer
# To:
local   all   postgres   trust

# Or for TCP connections:
# host    all   all   127.0.0.1/32   trust

# Restart PostgreSQL
sudo systemctl restart postgresql
```

**Solution E: Complete Database Reset**
```bash
# Stop PostgreSQL
sudo systemctl stop postgresql

# Drop and recreate database
sudo -u postgres psql -c "DROP DATABASE IF EXISTS maybe_db;"
sudo -u postgres psql -c "CREATE DATABASE maybe_db;"

# Start PostgreSQL
sudo systemctl start postgresql

# Run migrations
cd /home/aj/Ashwin200423/project/May~be/backend
cargo run --release   # migrations run automatically at startup
```

---

### 2.2 Port Conflict (`EADDRINUSE` on Port 3000)

#### What is this?
The backend server cannot start because port 3000 is already occupied by another process.

#### Terminal Commands to Diagnose:
```bash
# Find process using port 3000
lsof -i :3000
lsof -ti :3000

# Or using ss
sudo ss -tulpn | grep 3000

# Or using netstat
sudo netstat -tulpn | grep 3000

# Get process details
ps aux | grep maybe-backend
```

#### Solutions:

**Solution A: Kill Process on Port 3000**
```bash
# Find PID
PORT_PID=$(lsof -ti :3000 2>/dev/null || echo "")

# Kill the process
if [ -n "$PORT_PID" ]; then
    kill -9 $PORT_PID
    echo "Killed process $PORT_PID on port 3000"
fi

# Verify port is free
lsof -i :3000 || echo "Port 3000 is now free"
```

**Solution B: Use Different Port**
```bash
# Temporarily use a different port
PORT=3001 cargo run --release

# Or update .env file
echo "PORT=3001" >> backend/.env
```

**Solution C: Kill the Backend Process**
```bash
# Stop the Rust backend
pkill -f maybe-backend
```

**Solution D: Prevent Auto-Start Conflicts**
```bash
# Check if another instance is auto-starting
systemctl list-units | grep maybe
systemctl list-units | grep backend

# Disable any conflicting services
sudo systemctl disable <service-name>
```

---

## 3. Complete Fix Script

Create this script as `fix_dev_environment.sh`:

```bash
#!/bin/bash
# Fix May~be development environment issues

set -e

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

PROJECT_ROOT="/home/aj/Ashwin200423/project/May~be"
cd "$PROJECT_ROOT"

echo "=========================================="
echo "  May~be - Development Environment Fix"
echo "=========================================="
echo ""

# Fix 1: ADB Issues
echo -e "${YELLOW}[Fix 1] Resetting ADB server...${NC}"
adb kill-server 2>/dev/null || true
sleep 2
adb start-server
echo -e "${GREEN}✓ ADB server restarted${NC}"
echo ""

# Fix 2: PostgreSQL Issues
echo -e "${YELLOW}[Fix 2] Checking PostgreSQL...${NC}"
if ! systemctl is-active --quiet postgresql; then
    echo "Starting PostgreSQL..."
    sudo systemctl start postgresql
    sleep 3
fi

# Verify PostgreSQL
if systemctl is-active --quiet postgresql; then
    echo -e "${GREEN}✓ PostgreSQL is running${NC}"
else
    echo -e "${RED}ERROR: Failed to start PostgreSQL${NC}"
    exit 1
fi

# Create database if not exists
echo "Ensuring database exists..."
sudo -u postgres psql -tc "SELECT 1 FROM pg_database WHERE datname = 'maybe_db';" 2>/dev/null | grep -q 1 || \
    sudo -u postgres psql -c "CREATE DATABASE maybe_db;"
echo -e "${GREEN}✓ Database ready${NC}"
echo ""

# Fix 3: Port Conflict
echo -e "${YELLOW}[Fix 3] Resolving port conflicts...${NC}"
PORT_PID=$(lsof -ti :3000 2>/dev/null || true)
if [ -n "$PORT_PID" ]; then
    echo "Killing process $PORT_PID on port 3000..."
    kill -9 $PORT_PID 2>/dev/null || true
    sleep 2
    echo -e "${GREEN}✓ Port 3000 cleared${NC}"
else
    echo -e "${GREEN}✓ Port 3000 is free${NC}"
fi
echo ""

# Fix 4: Clean Flutter Build
echo -e "${YELLOW}[Fix 4] Cleaning Flutter build...${NC}"
flutter clean
echo -e "${GREEN}✓ Build cleaned${NC}"
echo ""

# Fix 5: Install Dependencies
echo -e "${YELLOW}[Fix 5] Installing dependencies...${NC}"
flutter pub get
cd "$PROJECT_ROOT/backend"
cargo build --release
cd "$PROJECT_ROOT"
echo -e "${GREEN}✓ Dependencies installed${NC}"
echo ""

echo "=========================================="
echo "  All fixes applied!"
echo "=========================================="
echo ""
echo "Next steps:"
echo "  1. Start backend (runs migrations): cd backend && cargo run --release"
echo "  2. (migrations are embedded in the backend binary)"
echo "  3. Build APK: flutter build apk --release"
echo "  4. Install: adb install -r build/app/outputs/flutter-apk/app-release.apk"
```

Make it executable:
```bash
chmod +x fix_dev_environment.sh
./fix_dev_environment.sh
```

---

## 4. One-Command Recovery

For quick recovery from all common issues:

```bash
# Complete reset and rebuild
adb kill-server && sudo systemctl restart postgresql && pkill -f maybe-backend; flutter clean && flutter pub get && cd backend && cargo build --release && cd .. && echo "Environment reset complete. Run: cd backend && cargo run --release"
```

---

## 5. Verification Checklist

After applying fixes, verify everything works:

```bash
# 1. ADB connection
adb devices
# Expected: Device listed as "device"

# 2. PostgreSQL
sudo systemctl status postgresql
# Expected: Active (running)
psql -U postgres -c "SELECT 1;"
# Expected: 1

# 3. Port 3000
lsof -i :3000
# Expected: (empty)

# 4. Flutter
flutter doctor
# Expected: No issues

# 5. Backend
cd backend && cargo run --release
# Expected: migrations applied, server listening on :3000

# 6. Build
flutter build apk --release
# Expected: APK built successfully

# 7. Install
adb install -r build/app/outputs/flutter-apk/app-release.apk
# Expected: Success
```

---

## 6. Common Error Quick Reference

| Error | Cause | Quick Fix |
|-------|-------|-----------|
| `keystore2 ErrorCode(-100)` | Biometric/sensor issue | Reboot device or disable biometric auth |
| `Fingerprint21 NoSuchElementException` | Fingerprint HAL issue | Reboot device or clear fingerprints |
| `adb: no devices/emulators found` | ADB connection lost | `adb kill-server && adb start-server` |
| `P1001 Can't reach database` | PostgreSQL not running | `sudo systemctl start postgresql` |
| `EADDRINUSE :3000` | Port conflict | `kill -9 $(lsof -ti :3000)` |
| `Connection refused` | Database not created | `sudo -u postgres psql -c "CREATE DATABASE maybe_db;"` |
| `Permission denied` | PostgreSQL auth issue | Check `pg_hba.conf` authentication method |
| `APK install failed` | Previous version conflict | `adb uninstall com.maybe.app && adb install -r ...` |

---

## 7. Automated Deployment

Use the provided `setup_and_run.sh` script for one-command deployment:

```bash
# Make executable
chmod +x setup_and_run.sh

# Run
./setup_and_run.sh
```

This script will:
1. Verify ADB device connectivity
2. Start PostgreSQL if not running
3. Kill any process on port 3000
4. Run `flutter pub get`
5. Build release APK
6. Install APK on device
7. Build the Rust backend (`cargo build --release`)
8. Start the backend server (database migrations run at startup)
