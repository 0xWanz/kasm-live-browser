FROM kasmweb/chromium:1.16.1

USER root

# Google Chrome stable di atas Chromium bawaan Kasm + dependensi
RUN apt-get update && apt-get install -y --no-install-recommends \
      python3 curl ca-certificates fonts-liberation libu2f-udev \
 && curl -fsSL -o /tmp/chrome.deb https://dl.google.com/linux/direct/google-chrome-stable_current_amd64.deb \
 && apt-get install -y /tmp/chrome.deb \
 && rm -f /tmp/chrome.deb && rm -rf /var/lib/apt/lists/*

# CDP forwarder: mengekspos 9223 di dalam container -> forward ke Chrome 9222
COPY files/fwd.py /opt/fwd.py

# Wrapper browser: start Chrome + remote debugging + ekstensi dari /home/kasm-user/extensions
COPY files/chromium-browser /usr/bin/chromium-browser
RUN chmod +x /opt/fwd.py /usr/bin/chromium-browser

USER kasm-user
