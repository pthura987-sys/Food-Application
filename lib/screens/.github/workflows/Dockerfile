FROM alpine:3.20

WORKDIR /workspace
COPY pubspec.yaml ./
COPY lib ./lib

RUN apk add --no-cache bash

CMD ["bash", "-lc", "\
  set -e && \
  echo 'Checking my_first_app core files...' && \
  for f in \
    lib/main.dart \
    lib/firebase_options.dart \
    lib/screens/payment_dialog.dart \
    lib/screens/orders_page.dart \
    lib/screens/login_page.dart \
    lib/screens/home_page.dart \
    lib/screens/food_detail_page.dart; do \
    test -f \"$f\" || { echo \"MISSING: $f\"; exit 1; }; \
    echo \"OK: $f\"; \
  done \
"]