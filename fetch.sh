#!/bin/bash
set -eu
mkdir -p .build/models
cd .build/models
files=(silero_vad.onnx en-ru-uk.tzf)
for file in "${files[@]}"; do
  if [[ ! -s "$file.gz" ]]; then
    curl -fsSL --retry 3 "https://huggingface.co/TelegramMessenger/TinyASR/resolve/0b8ad96c026b90e3d47e20fa2b3d7b0c87a68239/models/$file.gz" -o "$file.tmp"
    gzip -t < "$file.tmp"
    mv "$file.tmp" "$file.gz"
  fi
done
shasum -a 256 -c ../../models.sha256
for file in "${files[@]}"; do
  gzip -dc "$file.gz" > "$file"
done
