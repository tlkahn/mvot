# Transliteration API Service

A Python Flask API service that provides script conversion using the [aksharamukha](https://github.com/virtualvinodh/aksharamukha-python) library.

## Features

- Auto-detect input script (IAST, Devanagari, Sharada, and 120+ other scripts)
- Convert between various Indic scripts and romanization methods
- RESTful JSON API
- Graceful error handling

## Project Structure

The project follows the standard "src/" layout:

```
lib/transliteration_api/
├── src/
│   └── transliteration_api/
│       ├── __init__.py
│       └── app.py          # Flask application
├── pyproject.toml          # Project configuration
├── requirements.txt        # Pip dependencies (fallback)
├── start.sh               # Startup script
└── README.md
```

## Setup

### Prerequisites

- Python 3.7 to 3.12 (Python 3.13+ not yet supported)
- pip (Python package manager) OR [uv](https://github.com/astral-sh/uv) (recommended for faster dependency management)

### Installation

1. Navigate to the service directory:
   ```bash
   cd lib/transliteration_api
   ```

2. Run the startup script:
   ```bash
   ./start.sh
   ```

   This will:
   - Automatically detect if `uv` is available (uses `uv` if found, otherwise falls back to `pip`)
   - Create a Python virtual environment
   - Install required dependencies (Flask, aksharamukha, etc.)
   - Start the Flask server on `http://127.0.0.1:5001`

### Using uv (Recommended)

If you have [uv](https://github.com/astral-sh/uv) installed, you can use it directly:

```bash
# Create virtual environment
uv venv

# Activate virtual environment
source .venv/bin/activate

# Sync dependencies from pyproject.toml
uv sync

# Run the server
uv run python src/transliteration_api/app.py
```

Or simply use the startup script which will automatically use uv if available:

```bash
./start.sh
```

## API Endpoints

### Health Check

```http
GET /health
```

**Response:**
```json
{
  "status": "ok"
}
```

### Auto-detect Script

```http
POST /autodetect
Content-Type: application/json

{
  "text": "rāmo rājamaniḥ"
}
```

**Response:**
```json
{
  "text": "rāmo rājamaniḥ",
  "detected_script": "IAST"
}
```

### Transliterate

```http
POST /transliterate
Content-Type: application/json

{
  "text": "rāmo rājamaniḥ",
  "from": "IAST",
  "to": "Devanagari"
}
```

**Response:**
```json
{
  "original": "rāmo rājamaniḥ",
  "transliterated": "रामो राजमनिः",
  "from_script": "IAST",
  "to_script": "Devanagari"
}
```

## Supported Scripts

The aksharamukha library supports 120+ scripts including:

- **Romanization:** IAST, ISO, Harvard-Kyoto, ITRANS, Velthuis, SLP1, etc.
- **Indian Scripts:** Devanagari, Bengali, Gujarati, Gurmukhi, Kannada, Malayalam, Odia, Tamil, Telugu, etc.
- **Historical Scripts:** Sharada, Grantha, Siddham, etc.

For a complete list, see: https://aksharamukha.appspot.com/

## Integration with Rails App

The Rails application uses `TransliterationService` (in `app/services/transliteration_service.rb`) to communicate with this API.

### Configuration

Set the API URL in your environment:

```bash
export TRANSLITERATION_API_URL=http://127.0.0.1:5001
```

Or edit `.envrc` in the project root.

### Usage in MarkdownImporter

When importing markdown texts:
1. The service auto-detects the script of each line
2. If the script is NOT Devanagari, it transliterates to Devanagari
3. The Devanagari text is saved to the `raw_line` field
4. The original text (if IAST or other romanization) is saved to the `iast` field

All verses are transliterated before anything is saved. If the service does not answer, or fails for a verse, nothing is imported.

## Development

### Manual Installation

If you prefer to set up manually:

```bash
# Create virtual environment
python3 -m venv venv

# Activate virtual environment
source venv/bin/activate

# Install dependencies
pip install -r requirements.txt

# Run the server
python src/transliteration_api/app.py
```

### Testing

Test the API with curl:

```bash
# Health check
curl http://127.0.0.1:5001/health

# Auto-detect
curl -X POST http://127.0.0.1:5001/autodetect \
  -H "Content-Type: application/json" \
  -d '{"text": "rāmo rājamaniḥ"}'

# Transliterate
curl -X POST http://127.0.0.1:5001/transliterate \
  -H "Content-Type: application/json" \
  -d '{"text": "rāmo rājamaniḥ", "from": "IAST", "to": "Devanagari"}'
```

## Troubleshooting

### Port Already in Use

If port 5001 is already in use, edit `app.py` to change the port:

```python
if __name__ == '__main__':
    app.run(host='127.0.0.1', port=5002, debug=False)
```

Then update the `TRANSLITERATION_API_URL` environment variable accordingly.

### Dependencies Not Installing

Ensure you have Python 3.7-3.12 and pip installed:

```bash
python3 --version
pip --version
```

If you have Python 3.13+, you'll need to install Python 3.12 or lower for compatibility with aksharamukha.

## License

This service uses the aksharamukha library. See https://github.com/virtualvinodh/aksharamukha-python for license information.
