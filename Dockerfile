FROM cirrusci/flutter:stable AS build

WORKDIR /app

# Copy pubspec files
COPY pubspec.yaml pubspec.lock ./

# Get dependencies
RUN flutter pub get

# Copy source code
COPY . .

# Build for Linux
RUN flutter build linux --release

# Runtime stage
FROM ubuntu:22.04

# Install runtime dependencies
RUN apt-get update && apt-get install -y \
    libgtk-3-0 \
    libnotify4 \
    libnss3 \
    libxss1 \
    libxtst6 \
    xdg-utils \
    libappindicator3-1 \
    libsecret-1-0 \
    libasound2 \
    && rm -rf /var/lib/apt/lists/*

# Copy built app from build stage
COPY --from=build /app/build/linux/x64/release/bundle /app/soundbridge

WORKDIR /app/soundbridge

# Run the app
CMD ["./soundbridge"]
