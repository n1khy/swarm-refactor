FROM python:3.12-slim
RUN useradd -m -u 10001 appuser
WORKDIR /app
COPY --chown=appuser:appuser . .
RUN pip install --no-cache-dir pytest || true
USER appuser
CMD ["pytest"]
