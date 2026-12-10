#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$REPO_ROOT"

if [ "$(id -u)" -eq 0 ]; then
  SUDO=""
else
  SUDO="sudo"
fi

install_java() {
  if command -v javac >/dev/null 2>&1; then
    local java_major
    java_major="$(java -version 2>&1 | awk -F '["\.]' '/version/ {print $2; exit}')"
    if [ -n "$java_major" ] && [ "$java_major" -ge 17 ]; then
      echo "Java ${java_major} JDK is already installed."
      return 0
    fi
  fi

  echo "Installing OpenJDK 17..."
  $SUDO apt-get update -qq
  $SUDO env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq openjdk-17-jdk-headless
}

configure_java_home() {
  local javac_path
  javac_path="$(readlink -f "$(command -v javac)")"
  export JAVA_HOME="$(dirname "$(dirname "$javac_path")")"
  export PATH="$JAVA_HOME/bin:$PATH"

  if [ -d /etc/profile.d ]; then
    printf 'export JAVA_HOME=%q\nexport PATH="$JAVA_HOME/bin:$PATH"\n' "$JAVA_HOME" \
      | $SUDO tee /etc/profile.d/java.sh >/dev/null
    $SUDO chmod 644 /etc/profile.d/java.sh
  fi
}

warm_maven_cache() {
  echo "Warming Maven wrapper and dependency cache..."
  chmod +x "$REPO_ROOT/mvnw"
  ./mvnw -B test-compile
}

healthcheck() {
  echo "Running environment healthcheck..."
  java -version
  javac -version

  local java_major
  java_major="$(java -version 2>&1 | awk -F '["\.]' '/version/ {print $2; exit}')"
  if [ -z "$java_major" ] || [ "$java_major" -lt 17 ]; then
    echo "ERROR: Java 17 or newer is required, found: ${java_major:-none}" >&2
    return 1
  fi

  ./mvnw -B --version
  ./mvnw -B -o test-compile
  echo "Healthcheck passed."
}

main() {
  install_java
  configure_java_home
  warm_maven_cache
  healthcheck
}

main "$@"
