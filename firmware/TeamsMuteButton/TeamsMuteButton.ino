/*
 * TeamsMuteButton — Waveshare ESP32-C6-Touch-LCD-1.47
 *
 * A touch-screen mute button for Microsoft Teams. Talks to the PC over the
 * board's USB-C port (USB Serial/JTAG, shows up as a COM port on Windows).
 * The PC side is teams_bridge.py, which reads and toggles Teams' mic button.
 *
 * Protocol (newline-terminated ASCII, 115200 baud — baud is ignored on USB CDC):
 *   PC  -> device : STATE MUTED | STATE UNMUTED | STATE NOCALL | STATE NOTEAMS
 *   PC  -> device : PING            (device replies PONG)
 *   device -> PC  : HELLO TeamsMuteButton 1.0   (on boot and on PING-less reconnect)
 *   device -> PC  : TOGGLE          (user tapped the screen)
 *
 * Arduino IDE settings:
 *   Board: "ESP32C6 Dev Module"   (esp32 core 3.x by Espressif)
 *   USB CDC On Boot: "Enabled"    <-- required, otherwise Serial isn't on the USB port
 *   Flash Size: 8MB
 * Library: "GFX Library for Arduino" (Moon On Our Nation), tested API of v1.5.9.
 *
 * Display init sequence and pinout are from Waveshare's official examples
 * (github.com/waveshareteam/ESP32-C6-Touch-LCD-1.47, Apache-2.0).
 */

#include <Arduino_GFX_Library.h>
#include <Wire.h>

// ---------------- Pins (from Waveshare's examples) ----------------
#define LCD_DC    15
#define LCD_CS    14
#define LCD_SCK    1
#define LCD_MOSI   2
#define LCD_RST   22
#define LCD_BL    23

#define TP_SDA    18
#define TP_SCL    19
#define TP_RST    20
#define TP_INT    21
#define AXS5106L_ADDR 0x63

// ---------------- Tunables ----------------
// The monitor-clip case (case/) mounts the board USB-UP so the cable hides behind the
// monitor, which means the board sits inverted — so the display is flipped by default.
// Set this to 0 if you mount the board USB-down, or if the picture shows upside down.
#define SCREEN_FLIP 1

static const uint8_t  BL_ACTIVE     = 255;   // backlight while in a call
static const uint8_t  BL_IDLE       = 60;    // backlight when no call / no PC
static const uint32_t HOST_TIMEOUT  = 4000;  // ms without a STATE line => "Waiting for PC"
static const uint32_t TAP_GAP_MS    = 250;   // touch reports closer than this = same tap
static const uint32_t PENDING_MS    = 2500;  // give up waiting for confirmation after this

// ---------------- Display ----------------
Arduino_DataBus *bus = new Arduino_HWSPI(LCD_DC, LCD_CS, LCD_SCK, LCD_MOSI);
Arduino_GFX *gfx = new Arduino_ST7789(bus, LCD_RST, 0 /*rotation*/, false /*IPS*/,
                                      172, 320, 34, 0, 34, 0);

// JD9853 register init — verbatim from Waveshare's example.
static void lcd_reg_init() {
  static const uint8_t ops[] = {
    BEGIN_WRITE, WRITE_COMMAND_8, 0x11, END_WRITE, DELAY, 120,
    BEGIN_WRITE,
    WRITE_C8_D16, 0xDF, 0x98, 0x53,
    WRITE_C8_D8, 0xB2, 0x23,
    WRITE_COMMAND_8, 0xB7, WRITE_BYTES, 4, 0x00, 0x47, 0x00, 0x6F,
    WRITE_COMMAND_8, 0xBB, WRITE_BYTES, 6, 0x1C, 0x1A, 0x55, 0x73, 0x63, 0xF0,
    WRITE_C8_D16, 0xC0, 0x44, 0xA4,
    WRITE_C8_D8, 0xC1, 0x16,
    WRITE_COMMAND_8, 0xC3, WRITE_BYTES, 8, 0x7D, 0x07, 0x14, 0x06, 0xCF, 0x71, 0x72, 0x77,
    WRITE_COMMAND_8, 0xC4, WRITE_BYTES, 12, 0x00, 0x00, 0xA0, 0x79, 0x0B, 0x0A, 0x16, 0x79, 0x0B, 0x0A, 0x16, 0x82,
    WRITE_COMMAND_8, 0xC8, WRITE_BYTES, 32,
      0x3F, 0x32, 0x29, 0x29, 0x27, 0x2B, 0x27, 0x28, 0x28, 0x26, 0x25, 0x17, 0x12, 0x0D, 0x04, 0x00,
      0x3F, 0x32, 0x29, 0x29, 0x27, 0x2B, 0x27, 0x28, 0x28, 0x26, 0x25, 0x17, 0x12, 0x0D, 0x04, 0x00,
    WRITE_COMMAND_8, 0xD0, WRITE_BYTES, 5, 0x04, 0x06, 0x6B, 0x0F, 0x00,
    WRITE_C8_D16, 0xD7, 0x00, 0x30,
    WRITE_C8_D8, 0xE6, 0x14,
    WRITE_C8_D8, 0xDE, 0x01,
    WRITE_COMMAND_8, 0xB7, WRITE_BYTES, 5, 0x03, 0x13, 0xEF, 0x35, 0x35,
    WRITE_COMMAND_8, 0xC1, WRITE_BYTES, 3, 0x14, 0x15, 0xC0,
    WRITE_C8_D16, 0xC2, 0x06, 0x3A,
    WRITE_C8_D16, 0xC4, 0x72, 0x12,
    WRITE_C8_D8, 0xBE, 0x00,
    WRITE_C8_D8, 0xDE, 0x02,
    WRITE_COMMAND_8, 0xE5, WRITE_BYTES, 3, 0x00, 0x02, 0x00,
    WRITE_COMMAND_8, 0xE5, WRITE_BYTES, 3, 0x01, 0x02, 0x00,
    WRITE_C8_D8, 0xDE, 0x00,
    WRITE_C8_D8, 0x35, 0x00,
    WRITE_C8_D8, 0x3A, 0x05,
    WRITE_COMMAND_8, 0x2A, WRITE_BYTES, 4, 0x00, 0x22, 0x00, 0xCD,
    WRITE_COMMAND_8, 0x2B, WRITE_BYTES, 4, 0x00, 0x00, 0x01, 0x3F,
    WRITE_C8_D8, 0xDE, 0x02,
    WRITE_COMMAND_8, 0xE5, WRITE_BYTES, 3, 0x00, 0x02, 0x00,
    WRITE_C8_D8, 0xDE, 0x00,
    WRITE_C8_D8, 0x36, 0x00,
    WRITE_COMMAND_8, 0x21,
    END_WRITE,
    DELAY, 10,
    BEGIN_WRITE, WRITE_COMMAND_8, 0x29, END_WRITE
  };
  bus->batchOperation(ops, sizeof(ops));
}

// ---------------- Touch (minimal AXS5106L reader) ----------------
static volatile bool g_touch_irq = false;
static void IRAM_ATTR touch_isr() { g_touch_irq = true; }

static void touch_init() {
  Wire.begin(TP_SDA, TP_SCL);
  pinMode(TP_RST, OUTPUT);
  digitalWrite(TP_RST, LOW);  delay(200);
  digitalWrite(TP_RST, HIGH); delay(300);
  pinMode(TP_INT, INPUT_PULLUP);
  attachInterrupt(TP_INT, touch_isr, FALLING);
}

// Returns true if the controller reports at least one finger since last call.
static bool touch_poll() {
  if (!g_touch_irq) return false;
  g_touch_irq = false;
  uint8_t d[14] = {0};
  Wire.beginTransmission(AXS5106L_ADDR);
  Wire.write(0x01);
  if (Wire.endTransmission() != 0) return false;
  if (Wire.requestFrom((uint8_t)AXS5106L_ADDR, (size_t)14) != 14) return false;
  Wire.readBytes(d, 14);
  return d[1] > 0;  // number of touch points
}

// ---------------- State ----------------
enum UiState { ST_WAITING, ST_NOTEAMS, ST_NOCALL, ST_UNMUTED, ST_MUTED };
static UiState  g_state        = ST_WAITING;
static UiState  g_drawn        = (UiState)255;
static bool     g_pending      = false;     // tapped, waiting for PC to confirm
static bool     g_pendingDrawn = false;
static uint32_t g_pendingSince = 0;
static uint32_t g_lastHost     = 0;
static uint32_t g_lastTouch    = 0;
static bool     g_everHost     = false;

// ---------------- Colors ----------------
#define C_BG       RGB565(10, 10, 14)
#define C_GREEN    RGB565(22, 163, 74)
#define C_RED      RGB565(220, 38, 38)
#define C_GREY     RGB565(64, 64, 72)
#define C_DIM      RGB565(150, 150, 160)
#define C_WHITE    RGB565_WHITE

static const int CX = 86;    // screen center x (172/2)
static const int CY = 140;   // button center y
static const int R  = 72;    // button radius

static void centerText(const char *s, int y, uint8_t size, uint16_t color) {
  gfx->setTextSize(size);
  gfx->setTextColor(color);
  int16_t x1, y1; uint16_t w, h;
  gfx->getTextBounds(s, 0, 0, &x1, &y1, &w, &h);
  gfx->setCursor(CX - (int)w / 2, y);
  gfx->print(s);
}

static void thickLine(int x0, int y0, int x1, int y1, int t, uint16_t c) {
  for (int i = -t / 2; i <= t / 2; i++) {
    gfx->drawLine(x0 + i, y0, x1 + i, y1, c);
    gfx->drawLine(x0, y0 + i, x1, y1 + i, c);
  }
}

// Microphone glyph centred on (cx, cy). `slash` draws the muted bar.
static void drawMic(int cx, int cy, uint16_t fg, uint16_t bg, bool slash) {
  gfx->fillRoundRect(cx - 14, cy - 40, 28, 50, 14, fg);       // capsule
  gfx->fillArc(cx, cy - 4, 28, 23, 0, 180, fg);               // U-shaped holder
  gfx->fillRect(cx - 3, cy + 24, 6, 12, fg);                  // stem
  gfx->fillRoundRect(cx - 17, cy + 34, 34, 6, 3, fg);         // base
  if (slash) {
    thickLine(cx - 34, cy - 42, cx + 30, cy + 40, 9, bg);     // gap so slash reads cleanly
    thickLine(cx - 32, cy - 44, cx + 32, cy + 38, 5, fg);
  }
}

static void render() {
  if (g_state == g_drawn && g_pending == g_pendingDrawn) return;
  g_drawn = g_state;
  g_pendingDrawn = g_pending;

  uint16_t ring, label;
  const char *title, *sub;
  bool slash = false, active = false;

  switch (g_state) {
    case ST_UNMUTED: ring = C_GREEN; label = C_WHITE; title = "LIVE";   sub = "Tap to mute";   active = true; break;
    case ST_MUTED:   ring = C_RED;   label = C_WHITE; title = "MUTED";  sub = "Tap to unmute"; active = true; slash = true; break;
    case ST_NOCALL:  ring = C_GREY;  label = C_DIM;   title = "No call";  sub = "Teams is idle";  break;
    case ST_NOTEAMS: ring = C_GREY;  label = C_DIM;   title = "Teams";    sub = "not running";    break;
    default:         ring = C_GREY;  label = C_DIM;   title = "Waiting";  sub = "for PC app";     break;
  }

  analogWrite(LCD_BL, active ? BL_ACTIVE : BL_IDLE);
  gfx->fillScreen(C_BG);

  // Whole-screen colour band at the top so state is visible from an angle.
  gfx->fillRect(0, 0, 172, 8, ring);
  gfx->fillRect(0, 312, 172, 8, ring);

  gfx->fillCircle(CX, CY, R, ring);
  if (g_pending) gfx->drawCircle(CX, CY, R + 6, C_WHITE), gfx->drawCircle(CX, CY, R + 7, C_WHITE);
  drawMic(CX, CY, C_WHITE, ring, slash);

  centerText(title, 236, 3, label);
  centerText(g_pending ? "..." : sub, 272, 1, C_DIM);
}

// ---------------- Serial (USB CDC) ----------------
static char   g_line[48];
static size_t g_len = 0;

static void handleLine(const char *s) {
  if (strncmp(s, "STATE ", 6) == 0) {
    const char *v = s + 6;
    UiState ns = g_state;
    if      (!strcmp(v, "MUTED"))   ns = ST_MUTED;
    else if (!strcmp(v, "UNMUTED")) ns = ST_UNMUTED;
    else if (!strcmp(v, "NOCALL"))  ns = ST_NOCALL;
    else if (!strcmp(v, "NOTEAMS")) ns = ST_NOTEAMS;
    else return;
    if (g_pending && ns != g_state) g_pending = false;   // toggle confirmed
    g_state = ns;
    g_lastHost = millis();
    g_everHost = true;
  } else if (!strcmp(s, "PING")) {
    Serial.println("PONG");
    g_lastHost = millis();
  } else if (!strcmp(s, "HELLO?")) {
    Serial.println("HELLO TeamsMuteButton 1.0");
  }
}

static void pollSerial() {
  while (Serial.available()) {
    char c = (char)Serial.read();
    if (c == '\r') continue;
    if (c == '\n') {
      g_line[g_len] = 0;
      if (g_len) handleLine(g_line);
      g_len = 0;
    } else if (g_len < sizeof(g_line) - 1) {
      g_line[g_len++] = c;
    } else {
      g_len = 0;  // overflow: drop line
    }
  }
}

// ---------------- Setup / loop ----------------
void setup() {
  Serial.begin(115200);
#if ARDUINO_USB_CDC_ON_BOOT
  Serial.setTxTimeoutMs(0);  // never block if the PC isn't reading
#endif

  gfx->begin();
  lcd_reg_init();
  gfx->setRotation(SCREEN_FLIP ? 2 : 0);  // taps work anywhere, so touch needs no change
  pinMode(LCD_BL, OUTPUT);
  analogWrite(LCD_BL, BL_IDLE);

  touch_init();
  render();
  Serial.println("HELLO TeamsMuteButton 1.0");
}

void loop() {
  pollSerial();
  uint32_t now = millis();

  // Touch → TOGGLE. One message per tap; holding the finger down doesn't repeat.
  if (touch_poll()) {
    bool newTap = (now - g_lastTouch) > TAP_GAP_MS;
    g_lastTouch = now;
    if (newTap && (g_state == ST_MUTED || g_state == ST_UNMUTED) && !g_pending) {
      Serial.println("TOGGLE");
      g_pending = true;
      g_pendingSince = now;
    }
  }

  if (g_pending && now - g_pendingSince > PENDING_MS) g_pending = false;

  if (g_everHost && now - g_lastHost > HOST_TIMEOUT && g_state != ST_WAITING) {
    g_state = ST_WAITING;
    g_pending = false;
  }

  render();
  delay(10);
}
