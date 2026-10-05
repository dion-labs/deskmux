#!/bin/zsh
set -euo pipefail
cd "${0:A:h:h}"
mkdir -p .build/ddc-validation
clang -fmodules -fsanitize=address -g -I Vendor/m1ddc/headers \
  Scripts/check-ddc-reply.m Vendor/m1ddc/sources/i2c.m \
  -framework Foundation -framework CoreDisplay -o .build/ddc-validation/check-ddc-reply
.build/ddc-validation/check-ddc-reply
