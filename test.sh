#!/bin/bash
set -eu
source env.sh
say -v Milena -o .build/test.aiff 'Сегодня прекрасная погода. Проверяем распознавание русского языка.'
afconvert .build/test.aiff .build/test.wav -f WAVE -d LEF32@16000 -c 1
swiftc -import-objc-header .build/tinyasr/include/tinyasr.h Sources/Decoder.swift Tests/main.swift .build/tinyasr/target/release/libtinyasr.a -o .build/test
.build/test .build/models .build/test.wav
swift Tests/Localization.swift .build/stage/MacDictate.app
