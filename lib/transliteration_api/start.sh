#!/bin/bash
# Startup script for the Transliteration API service

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

echo "Starting Transliteration API service..."

# Check if uv is available
if command -v uv &> /dev/null; then
    echo "Using uv for dependency management..."

    # Create virtual environment if it doesn't exist
    if [ ! -d ".venv" ]; then
        echo "Creating virtual environment with uv..."
        uv venv
    fi

    # Sync dependencies
    echo "Syncing dependencies..."
    uv sync

    # Start the Flask app with uv
    echo "Starting Flask server on http://127.0.0.1:5001"
    uv run python src/transliteration_api/app.py
else
    echo "Using pip for dependency management..."

    # Check if virtual environment exists
    if [ ! -d "venv" ]; then
        echo "Creating virtual environment..."
        python3 -m venv venv
    fi

    # Activate virtual environment
    echo "Activating virtual environment..."
    source venv/bin/activate

    # Install dependencies
    echo "Installing dependencies..."
    pip install -q --upgrade pip
    pip install -q -r requirements.txt

    # Start the Flask app
    echo "Starting Flask server on http://127.0.0.1:5001"
    python src/transliteration_api/app.py
fi
