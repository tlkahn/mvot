#!/usr/bin/env python3
"""
Transliteration API Service
Uses aksharamukha to convert between various Indic scripts
"""

from flask import Flask, request, jsonify
from flask_cors import CORS
from aksharamukha.transliterate import convert, auto_detect
import logging

app = Flask(__name__)
CORS(app)

# Configure logging
logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)

@app.route('/health', methods=['GET'])
def health():
    """Health check endpoint"""
    return jsonify({'status': 'ok'})

@app.route('/transliterate', methods=['POST'])
def transliterate():
    """
    Convert text from one script to another.

    Expected JSON payload:
    {
        "text": "text to convert",
        "from": "IAST",
        "to": "Devanagari"
    }

    Returns:
    {
        "original": "input text",
        "transliterated": "converted text",
        "from_script": "IAST",
        "to_script": "Devanagari"
    }
    """
    try:
        data = request.get_json()

        if not data:
            return jsonify({'error': 'No JSON payload provided'}), 400

        text = data.get('text', '').strip()
        from_script = data.get('from', 'IAST')
        to_script = data.get('to', 'Devanagari')

        if not text:
            return jsonify({'error': 'Text field is required'}), 400

        logger.info(f"Transliterating from {from_script} to {to_script}: {text[:50]}...")

        # Perform transliteration using aksharamukha's convert function
        # nativize=False: don't use native representation
        # preoptions='': no preprocessing options
        # postoptions='': no postprocessing options
        result = convert(from_script, to_script, text, False, '', '')

        return jsonify({
            'original': text,
            'transliterated': result,
            'from_script': from_script,
            'to_script': to_script
        })

    except Exception as e:
        logger.error(f"Transliteration error: {str(e)}")
        return jsonify({'error': str(e)}), 500

@app.route('/autodetect', methods=['POST'])
def autodetect():
    """
    Auto-detect the script of the provided text using aksharamukha's built-in detection.

    Expected JSON payload:
    {
        "text": "text to analyze"
    }

    Returns:
    {
        "text": "input text",
        "detected_script": "IAST" or "Devanagari" etc.
    }
    """
    try:
        data = request.get_json()

        if not data:
            return jsonify({'error': 'No JSON payload provided'}), 400

        text = data.get('text', '').strip()

        if not text:
            return jsonify({'error': 'Text field is required'}), 400

        logger.info(f"Detecting script for: {text[:50]}...")

        # Use aksharamukha's auto_detect function
        detected = auto_detect(text)

        return jsonify({
            'text': text,
            'detected_script': detected
        })

    except Exception as e:
        logger.error(f"Script detection error: {str(e)}")
        return jsonify({'error': str(e)}), 500

if __name__ == '__main__':
    app.run(host='127.0.0.1', port=5001, debug=False)
