# Dockerfile root repo — untuk hosting yang membangun dari root repo
# (mis. Koyeb, Fly, Northflank). Isi programnya tetap server/app.py.
# Di Render, yang dipakai adalah server/Dockerfile dengan
# Root Directory = server (file root ini diabaikan Render).
FROM python:3.12-slim

WORKDIR /app
COPY server/requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY server/app.py .

ENV PORT=8000
EXPOSE 8000
CMD ["python", "app.py"]
