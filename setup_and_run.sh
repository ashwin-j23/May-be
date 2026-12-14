#!/bin/bash
# May~be — Setup and Run Automation Script
# This script handles the complete deployment sequence for the May~be project
# It verifies device connectivity, starts PostgreSQL, resolves port conflicts,
# builds the Flutter app, and starts the backend server.

set -e  # Exit on error

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo "=========================================="
echo "  May~be - Setup and Run Script"
echo "=========================================="
echo ""

# Configuration
PROJECT_ROOT="/home/aj/Ashwin200423/project/May~be"
ANDROID_APP_ID="com.maybe.app"
APK_PATH="$PROJECT_ROOT/build/app/outputs/flutter-apk/app-release.apk"
BACKEND_PORT=3000

cd "$PROJECT_ROOT"

# ==========================================
# Step 1: Verify Device Connectivity
# ==========================================
echo -e "${YELLOW}[1/7] Verifying ADB device connectivity...${NC}"

if ! command -v adb &> /dev/null; then
    echo -e "${RED}ERROR: ADB is not installed. Please install android-tools.${NC}" >&2
    exit 1
fi

# Check if any device is connected
DEVICE_COUNT=$(adb devices | grep -c "device" || true)
if [[ "$DEVICE_COUNT" -eq 0 ]]; then
    echo -e "${RED}ERROR: No Android device/emulator found.${NC}" >&2
    echo "Please ensure:"
    echo "  1. USB debugging is enabled on your device"
    echo "  2. Device is connected via USB or WiFi"
    echo "  3. Run 'adb devices' to verify"
    exit 1
fi

# Get device ID
DEVICE_ID=$(adb devices | grep "device" | head -n1 | awk '{print $1}')
echo -e "${GREEN}✓ Device connected: $DEVICE_ID${NC}"

# ==========================================
# Step 2: Ensure PostgreSQL is Running
# ==========================================
echo -e "${YELLOW}[2/7] Checking PostgreSQL service...${NC}"

# Try system PostgreSQL first
if systemctl is-active --quiet postgresql 2>/dev/null; then
    echo -e "${GREEN}✓ System PostgreSQL is running${NC}"
    # Create database if it doesn't exist
    sudo -u postgres psql -tc "SELECT 1 FROM pg_database WHERE datname = 'maybe_db';" 2>/dev/null | grep -q 1 || \
        sudo -u postgres psql -c "CREATE DATABASE maybe_db;" 2>/dev/null || true
else
    echo -e "${YELLOW}System PostgreSQL not available. Starting local PostgreSQL instance...${NC}"
    
    # Initialize local PostgreSQL cluster if needed
    if [[ ! -d "$HOME/postgres_data" ]]; then
        echo "Initializing local PostgreSQL data directory..."
        mkdir -p "$HOME/postgres_data"
        initdb -D "$HOME/postgres_data" --auth=trust --encoding=UTF8 2>&1 | tail -5
    fi
    
    # Create socket directory
    mkdir -p "$HOME/postgresql"
    
    # Start PostgreSQL with local configuration
    pg_ctl -D "$HOME/postgres_data" -l "$HOME/postgres_data/logfile" \
        -o "-p 5432 -h 127.0.0.1 -k $HOME/postgresql" start 2>&1
    
    sleep 3
    
    # Create database if it doesn't exist
    PGHOST="$HOME/postgresql" psql -U $(whoami) -p 5432 -d postgres -tc "SELECT 1 FROM pg_database WHERE datname = 'maybe_db';" 2>/dev/null | grep -q 1 || \
        PGHOST="$HOME/postgresql" psql -U $(whoami) -p 5432 -d postgres -c "CREATE DATABASE maybe_db;" 2>/dev/null || true
    
    echo -e "${GREEN}✓ Local PostgreSQL started successfully${NC}"
fi

# ==========================================
# Step 3: Resolve Port Conflict
# ==========================================
echo -e "${YELLOW}[3/7] Checking port $BACKEND_PORT...${NC}"

# Check if port is in use
PORT_PID=$(lsof -ti :$BACKEND_PORT 2>/dev/null || true)
if [[ -n "$PORT_PID" ]]; then
    echo -e "${YELLOW}Port $BACKEND_PORT is in use by PID(s): $PORT_PID${NC}"
    echo "Killing existing process(es)..."
    kill -9 $PORT_PID 2>/dev/null || true
    sleep 2
    echo -e "${GREEN}✓ Port $BACKEND_PORT cleared${NC}"
else
    echo -e "${GREEN}✓ Port $BACKEND_PORT is available${NC}"
fi

# ==========================================
# Step 4: Flutter Dependencies
# ==========================================
echo -e "${YELLOW}[4/7] Installing Flutter dependencies...${NC}"

if [[ ! -f "pubspec.yaml" ]]; then
    echo -e "${RED}ERROR: pubspec.yaml not found. Are you in the project root?${NC}" >&2
    exit 1
fi

flutter pub get
echo -e "${GREEN}✓ Flutter dependencies installed${NC}"

# ==========================================
# Step 5: Build and Install APK
# ==========================================
echo -e "${YELLOW}[5/7] Building release APK...${NC}"

flutter build apk --release --obfuscate --split-debug-info=build/app/outputs/symbols

if [[ ! -f "$APK_PATH" ]]; then
    echo -e "${RED}ERROR: APK build failed${NC}" >&2
    exit 1
fi

echo -e "${GREEN}✓ APK built successfully: $APK_PATH${NC}"

echo -e "${YELLOW}Installing APK on device...${NC}"
adb install -r "$APK_PATH"
echo -e "${GREEN}✓ APK installed on device${NC}"

# ==========================================
# Step 6: Backend Setup
# ==========================================
echo -e "${YELLOW}[6/7] Setting up backend...${NC}"

cd "$PROJECT_ROOT/backend"

if [[ ! -f "Cargo.toml" ]]; then
    echo -e "${RED}ERROR: Backend Cargo.toml not found${NC}" >&2
    exit 1
fi

if ! command -v cargo &> /dev/null; then
    echo -e "${RED}ERROR: Rust (cargo) not found. Install it from https://rustup.rs first.${NC}" >&2
    exit 1
fi

# Setup environment file
if [[ ! -f ".env" ]]; then
    echo "Creating .env file from template..."
    cp .env.example .env 2>/dev/null || true

    # Generate random JWT secret
    RANDOM_SECRET=$(openssl rand -hex 32 2>/dev/null || echo "change-me-in-production")

    # Update .env with generated values
    if [[ -f ".env" ]]; then
        sed -i "s|DATABASE_URL=.*|DATABASE_URL=\"postgresql://$(whoami)@localhost:5432/maybe_db\"|g" .env
        sed -i "s|JWT_SECRET=.*|JWT_SECRET=\"$RANDOM_SECRET\"|g" .env
    fi
fi

# Build the Rust backend. Database migrations are embedded in the binary
# and run automatically when the server starts.
echo "Building backend (Rust)..."
cargo build --release

echo -e "${GREEN}✓ Backend setup complete${NC}"

# ==========================================
# Step 7: Start Backend Server
# ==========================================
echo -e "${YELLOW}[7/7] Starting backend server...${NC}"

# Check if port is still available
PORT_PID=$(lsof -ti :$BACKEND_PORT 2>/dev/null || true)
if [[ -n "$PORT_PID" ]]; then
    echo -e "${YELLOW}Port $BACKEND_PORT still in use. Killing process $PORT_PID...${NC}"
    kill -9 $PORT_PID 2>/dev/null || true
    sleep 2
fi

echo "Starting backend server on http://localhost:$BACKEND_PORT"
./target/release/maybe-backend &
BACKEND_PID=$!

echo -e "${GREEN}✓ Backend started with PID: $BACKEND_PID${NC}"

# ==========================================
# Summary
# ==========================================
echo ""
echo "=========================================="
echo "  Setup Complete!"
echo "=========================================="
echo ""
echo "Services running:"
echo "  - Android App: $ANDROID_APP_ID (device: $DEVICE_ID)"
echo "  - Backend API: http://localhost:$BACKEND_PORT (PID: $BACKEND_PID)"
echo "  - PostgreSQL: Running"
echo ""
echo "To view backend logs:"
echo "  cd $PROJECT_ROOT/backend && cargo run --release"
echo ""
echo "To view Flutter logs:"
echo "  adb logcat -s flutter | grep \"com.maybe.app\""
echo ""
echo "Press Ctrl+C to stop all services"

# Function to cleanup on exit
cleanup() {
    echo ""
    echo "Stopping services..."
    if [[ -n "$BACKEND_PID" ]]; then
        kill $BACKEND_PID 2>/dev/null || true
    fi
    echo "Done."
}

trap cleanup EXIT

# Wait indefinitely
wait
