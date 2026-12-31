FROM nicolargo/glances:latest

# /app holds the glances package, so the script imports it like the upstream command.
COPY start-mcp.py /app/start-mcp.py
ENTRYPOINT ["python", "/app/start-mcp.py"]
CMD []
