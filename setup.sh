#!/bin/bash
set -e

echo "================================================"
echo "  May~be - Live Deployment Setup"
echo "================================================"
echo ""

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Check prerequisites
echo "Checking prerequisites..."

if ! command -v flutter &> /dev/null; then
    echo -e "${RED}ERROR: Flutter not found. Install Flutter 3.24+ first.${NC}" >&2
    exit 1
fi

if ! command -v node &> /dev/null; then
    echo -e "${RED}ERROR: Node.js not found. Install Node.js 22+ first.${NC}" >&2
    exit 1
fi

if ! command -v npm &> /dev/null; then
    echo -e "${RED}ERROR: npm not found. Install npm first.${NC}" >&2
    exit 1
fi

echo -e "${GREEN}✓ Prerequisites check passed${NC}"
echo ""

# Ask deployment type
echo "Select deployment type:"
echo "1) Local development (full stack)"
echo "2) Backend only (Docker)"
echo "3) Flutter client only"
echo "4) All platforms build"
read -p "Enter choice [1-4]: " choice

case $choice in
    1)
        echo ""
        echo "Setting up local development environment..."
        
        # Backend setup
        echo ""
        echo "--- Backend Setup ---"
        cd backend
        
        if [[ ! -f .env ]]; then
            echo "Creating backend/.env from .env.example..."
            cp .env.example .env
            echo -e "${YELLOW}⚠ Please edit backend/.env with your credentials${NC}"
        fi
        
        echo "Installing backend dependencies..."
        npm ci --ignore-scripts
        
        echo "Generating Prisma client..."
        npm run prisma:generate
        
        echo "Running database migrations..."
        npm run prisma:migrate
        
        echo ""
        echo -e "${GREEN}✓ Backend setup complete${NC}"
        echo "  Start backend with: cd backend && npm run dev"
        
        # Flutter setup
        echo ""
        echo "--- Flutter Client Setup ---"
        cd ..
        
        echo "Installing Flutter dependencies..."
        flutter pub get
        
        echo "Generating code..."
        flutter pub run build_runner build --delete-conflicting-outputs
        
        echo ""
        echo -e "${GREEN}✓ Flutter setup complete${NC}"
        echo "  Run app with: flutter run --flavor development"
        ;;
        
    2)
        echo ""
        echo "Setting up backend with Docker..."
        
        if ! command -v docker &> /dev/null; then
            echo -e "${RED}ERROR: Docker not found. Install Docker first.${NC}" >&2
            exit 1
        fi
        
        if ! command -v docker-compose &> /dev/null && ! docker compose version &> /dev/null; then
            echo -e "${RED}ERROR: Docker Compose not found. Install Docker Compose first.${NC}" >&2
            exit 1
        fi
        
        echo "Starting PostgreSQL and backend with Docker Compose..."
        docker compose up -d
        
        echo ""
        echo -e "${GREEN}✓ Backend is starting${NC}"
        echo "  Check status: docker compose ps"
        echo "  View logs: docker compose logs -f backend"
        echo "  Health check: curl http://localhost:3000/health"
        ;;
        
    3)
        echo ""
        echo "Setting up Flutter client only..."
        
        flutter pub get
        flutter pub run build_runner build --delete-conflicting-outputs
        
        echo ""
        echo "Select platform:"
        echo "1) Linux desktop"
        echo "2) Android"
        echo "3) iOS (macOS only)"
        echo "4) Web"
        read -p "Enter choice [1-4]: " platform
        
        case $platform in
            1)
                flutter run -d linux --flavor development
                ;;
            2)
                flutter run -d android --flavor development
                ;;
            3)
                flutter run -d ios --flavor development
                ;;
            4)
                flutter run -d chrome --web-renderer canvaskit
                ;;
            *)
                echo -e "${RED}Invalid choice${NC}"
                exit 1
                ;;
        esac
        ;;
        
    4)
        echo ""
        echo "Building all platforms..."
        
        echo ""
        echo "--- Building Android ---"
        chmod +x build_android.sh
        ./build_android.sh
        
        echo ""
        echo "--- Building iOS ---"
        chmod +x build_ios.sh
        ./build_ios.sh
        
        echo ""
        echo "--- Building Web ---"
        chmod +x build_web.sh
        ./build_web.sh
        
        echo ""
        echo -e "${GREEN}✓ All platforms built successfully${NC}"
        ;;
        
    *)
        echo -e "${RED}Invalid choice${NC}"
        exit 1
        ;;
esac

echo ""
echo "================================================"
echo -e "${GREEN}  Setup Complete!${NC}"
echo "================================================"
echo ""
echo "Next steps:"
echo "1. Configure platform credentials in lib/shared/constants/platforms.dart"
echo "2. Set up backend webhooks for Patreon/GitHub Sponsors"
echo "3. Test authentication flow with each platform"
echo "4. Review DEPLOYMENT.md for production deployment"
echo ""
