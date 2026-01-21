# Dockerfile for the Transliteration API service
# Uses aksharamukha to convert between various Indic scripts

FROM python:3.12-slim

WORKDIR /app

# Install dependencies first for better caching
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

# Copy the application source
COPY src/ ./src/

# Create non-root user for security
RUN useradd --create-home appuser
USER appuser

# Expose the API port
EXPOSE 5001

# Run the Flask app, binding to 0.0.0.0 for container access
CMD ["python", "-c", "from src.transliteration_api.app import app; app.run(host='0.0.0.0', port=5001)"]
