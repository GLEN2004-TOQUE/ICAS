#include <WiFi.h>
#include <WiFiClientSecure.h>
#include <HTTPClient.h>
#include <WebServer.h>
#include <time.h>
#include <string.h>
#include <OneWire.h>
#include <DallasTemperature.h>

// =====================================================
// ICAS WATER MONITORING SYSTEM
// TWO-TANK / ONE-CODE VERSION
// VERSION: PH-CALIBRATED-WIFI-V5-HOURLY-HISTORY
// =====================================================
//
// Local phone / browser (same Wi-Fi):
//   http://<ESP32-IP>/data
//
// ICAS app anywhere with internet:
//   Live snapshot, replaced in place:  tanks/tank_001
//   One new document per Philippine hour:
//     tanks/tank_001/readings/tank_001_hourly_YYYYMMDDTHH
//   Research collections at 00:00, 08:00 and 16:00 PHT
//   from 23 Nov 2026 through 6 Dec 2026:
//     tanks/tank_001/research_collections/tank_001_research_YYYYMMDDTHH
//
// Flash ESP32 #2 with TANK_ID 2. Each unit writes only its own tank.
// Hours that already passed are not backfilled.
//
// Arduino Library Manager:
//   - OneWire
//   - DallasTemperature
// =====================================================


// =====================================================
// TANK IDENTIFICATION
// =====================================================
//
// ESP32 #1 / Tank 1:
// #define TANK_ID 1
//
// ESP32 #2 / Tank 2:
// #define TANK_ID 2
//
#define TANK_ID 1


// =====================================================
// WIFI / HOTSPOT SETTINGS
// =====================================================
//
// PALITAN ITO GAMIT ANG HOTSPOT NAME AT PASSWORD MO
//
const char* WIFI_SSID = "icasapp";
const char* WIFI_PASSWORD = "icassystem";


// =====================================================
// FIREBASE FIRESTORE  —  project icas-c80ee
// =====================================================
//
// Create Firestore in Firebase Console first, then publish
// the rules from mobile_app/firestore.rules.
//
const char* FIREBASE_PROJECT_ID = "icas-c80ee";
const char* FIREBASE_API_KEY = "AIzaSyBq4-6kRpSY-mxkMO2XzU2_mura43dRuD8";
const unsigned long FIRESTORE_MIN_INTERVAL_MS = 3000;

// Philippine Standard Time. Hourly documents and the 00:00 / 08:00 / 16:00
// research slots follow this clock. The Philippines does not use daylight saving.
const long PHILIPPINES_OFFSET_SECONDS = 8L * 3600L;
const char* TIMESTAMP_OFFSET = "+08:00";


// Distance from the ultrasonic sensor face to the tank floor.
// water_level sent to the ICAS app = TANK_HEIGHT_CM - distance
const float TANK_HEIGHT_CM = 50.0;


#if TANK_ID == 1

const char* TANK_ID_STR = "tank_001";
const char* DEVICE_ID_STR = "esp32_001";

#elif TANK_ID == 2

const char* TANK_ID_STR = "tank_002";
const char* DEVICE_ID_STR = "esp32_002";

#endif


// =====================================================
// WEB SERVER
// =====================================================
WebServer server(80);
WiFiClientSecure firestoreClient;
unsigned long lastFirestorePublishMs = 0;

// Philippine hour key (YYYYMMDDHH) of the last history row actually written.
// -1 until the first successful hourly log. A new hour gets a new document.
// The same hour is never written twice, so a retry cannot replace it.
int lastLoggedHourKey = -1;
int lastLoggedResearchKey = -1;
unsigned long lastHourlyAttemptMs = 0;
unsigned long lastResearchAttemptMs = 0;


// =====================================================
// PIN DEFINITIONS
// =====================================================
#define PH_PIN 34
#define TURBIDITY_PIN 35

#define ONE_WIRE_BUS 4

#define TRIG_PIN 5
#define ECHO_PIN 18


// =====================================================
// SETTINGS
// =====================================================

// 20k + 20k voltage divider
const float DIVIDER_RATIO = 2.0;

// Turbidity threshold
#define TURBIDITY_THRESHOLD 2000


// =====================================================
// pH CALIBRATION
// =====================================================
//
// TANK 1 ACTUAL CALIBRATION:
//
// pH 7.00 = 2.3394 V
// pH 4.00 = 2.5540 V
//
// Equation:
// pH = (-13.9795 × Po Voltage) + 39.7036
//
// Tank 2 currently uses same calibration temporarily.
// =====================================================

#if TANK_ID == 1

const float PH_SLOPE = -13.9795;
const float PH_INTERCEPT = 39.7036;

#elif TANK_ID == 2

// TEMPORARY CALIBRATION
// Replace after calibrating Tank 2 probe.
const float PH_SLOPE = -13.9795;
const float PH_INTERCEPT = 39.7036;

#else

#error "TANK_ID must be 1 or 2"

#endif


// =====================================================
// TARGET pH RANGE
// =====================================================
const float PH_MIN = 6.5;
const float PH_MAX = 8.5;


// =====================================================
// TEMPERATURE RANGE
// =====================================================
const float TEMP_MIN = 20.0;
const float TEMP_MAX = 30.0;


// =====================================================
// DS18B20
// =====================================================
OneWire oneWire(ONE_WIRE_BUS);

DallasTemperature sensors(&oneWire);


// =====================================================
// SENSOR VARIABLES
// =====================================================

// pH
float currentPH = 0.0;
float currentPHADC = 0.0;
float currentPHGPIOVoltage = 0.0;
float currentPOVoltage = 0.0;

String phStatus = "UNKNOWN";


// Turbidity
float currentTurbidity = 0.0;
float currentTurbidityVoltage = 0.0;

String turbidityStatus = "UNKNOWN";


// Temperature
float currentTemperature = 0.0;

String temperatureStatus = "UNKNOWN";


// Ultrasonic
unsigned long duration = 0;

float currentDistance = -1.0;

String waterLevelStatus = "UNKNOWN";


// =====================================================
// TIMING
// =====================================================
unsigned long previousSensorMillis = 0;

// Sensor update every 1 second
const unsigned long SENSOR_INTERVAL = 1000;


// =====================================================
// FUNCTION DECLARATIONS
// =====================================================
void connectWiFi();

void handleRoot();

void handleData();

void readAllSensors();

void readPH();

void readTurbidity();

void readTemperature();

void readUltrasonic();

void publishFirestore();

void logHourlyReading();

void logResearchCollection();

bool currentLocalTime(struct tm* timeinfo);

int hourKeyFrom(struct tm* timeinfo);

bool inResearchWindow(struct tm* timeinfo);

String hourlyDocumentId(struct tm* timeinfo);

String researchDocumentId(struct tm* timeinfo);

String firestoreDocumentBody(
  const String& uuid,
  const char* recordKind,
  int collectionSlot
);

int createFirestoreDocument(
  const String& collectionPath,
  const String& documentId,
  const String& body
);

int patchFirestoreDocument(
  const String& documentPath,
  const String& body
);

String isoTimestamp();

String jsonNumber(float value, int decimals);

float turbidityNtu();

float waterLevelCm();


// =====================================================
// SETUP
// =====================================================
void setup() {

  Serial.begin(115200);

  delay(1500);


  // ===================================================
  // ESP32 ADC
  // ===================================================
  analogReadResolution(12);


  // ===================================================
  // SENSOR PINS
  // ===================================================
  pinMode(PH_PIN, INPUT);

  pinMode(TURBIDITY_PIN, INPUT);


  // ===================================================
  // ULTRASONIC
  // ===================================================
  pinMode(TRIG_PIN, OUTPUT);

  pinMode(ECHO_PIN, INPUT);

  digitalWrite(TRIG_PIN, LOW);


  // ===================================================
  // TEMPERATURE SENSOR
  // ===================================================
  sensors.begin();

  firestoreClient.setInsecure();


  // ===================================================
  // STARTUP DISPLAY
  // ===================================================
  Serial.println();

  Serial.println(
    "=========================================="
  );

  Serial.println(
    "     ICAS WATER MONITORING SYSTEM"
  );

  Serial.println(
    "=========================================="
  );

  Serial.print("TANK ID: ");

  Serial.println(TANK_ID);

  Serial.println(
    "VERSION: PH-CALIBRATED-WIFI-V4-FIRESTORE"
  );

  Serial.println();


  // ===================================================
  // pH CALIBRATION INFORMATION
  // ===================================================
  Serial.println("pH CALIBRATION:");


#if TANK_ID == 1

  Serial.println("Tank 1");

  Serial.println(
    "pH 7.00 = 2.3394 V"
  );

  Serial.println(
    "pH 4.00 = 2.5540 V"
  );

#elif TANK_ID == 2

  Serial.println("Tank 2");

  Serial.println(
    "TEMPORARY: Using Tank 1 calibration."
  );

  Serial.println(
    "Calibrate Tank 2 separately later."
  );

#endif


  Serial.println();

  Serial.println(
    "CRAYFISH TARGET pH:"
  );

  Serial.println(
    "6.50 - 8.50 = SAFE"
  );

  Serial.println();


  Serial.print(
    "DS18B20 Sensors detected: "
  );

  Serial.println(
    sensors.getDeviceCount()
  );

  Serial.println();


  // ===================================================
  // WIFI
  // ===================================================
  connectWiFi();

  configTime(
    PHILIPPINES_OFFSET_SECONDS,
    0,
    "pool.ntp.org",
    "time.nist.gov"
  );


  // ===================================================
  // WEB SERVER ROUTES
  // ===================================================

  // Home page
  server.on(
    "/",
    HTTP_GET,
    handleRoot
  );


  // JSON sensor API
  server.on(
    "/data",
    HTTP_GET,
    handleData
  );


  // ===================================================
  // START WEB SERVER
  // ===================================================
  server.begin();

  Serial.println(
    "ICAS WEB SERVER STARTED"
  );


  Serial.print(
    "Open in browser: http://"
  );

  Serial.print(
    WiFi.localIP()
  );

  Serial.println(
    "/data"
  );

  Serial.print(
    "Firestore live snapshot: tanks/"
  );

  Serial.println(
    TANK_ID_STR
  );

  Serial.print(
    "Firestore hourly history: tanks/"
  );

  Serial.print(
    TANK_ID_STR
  );

  Serial.println(
    "/readings"
  );

  Serial.println(
    "Timezone: Philippine Standard Time (UTC+8)"
  );


  Serial.println();

  Serial.println(
    "SYSTEM READY"
  );

  Serial.println(
    "=========================================="
  );

  Serial.println();


  // ===================================================
  // FIRST SENSOR READING
  // ===================================================
  readAllSensors();

  publishFirestore();

  logHourlyReading();

  logResearchCollection();
}


// =====================================================
// LOOP
// =====================================================
void loop() {

  // ===================================================
  // HANDLE REQUEST FROM ICAS APP
  // ===================================================
  server.handleClient();


  // ===================================================
  // WIFI RECONNECT
  // ===================================================
  if (WiFi.status() != WL_CONNECTED) {

    Serial.println(
      "WiFi disconnected."
    );

    connectWiFi();
  }


  // ===================================================
  // SENSOR UPDATE EVERY 1 SECOND
  // ===================================================
  unsigned long currentMillis =
      millis();


  if (
    currentMillis
    - previousSensorMillis
    >= SENSOR_INTERVAL
  ) {

    previousSensorMillis =
        currentMillis;

    readAllSensors();

    publishFirestore();

    logHourlyReading();

    logResearchCollection();
  }
}


// =====================================================
// WIFI CONNECTION
// =====================================================
void connectWiFi() {

  Serial.println();

  Serial.println(
    "=========================================="
  );

  Serial.println(
    "CONNECTING TO WIFI / HOTSPOT"
  );

  Serial.println(
    "=========================================="
  );


  Serial.print(
    "WiFi Name: "
  );

  Serial.println(
    WIFI_SSID
  );


  WiFi.mode(WIFI_STA);


  WiFi.begin(
    WIFI_SSID,
    WIFI_PASSWORD
  );


  Serial.print(
    "Connecting"
  );


  int attempts = 0;


  while (
    WiFi.status()
    != WL_CONNECTED
  ) {

    delay(500);

    Serial.print(".");

    attempts++;


    // Restart WiFi connection every 20 attempts
    if (attempts >= 20) {

      Serial.println();

      Serial.println(
        "Retrying WiFi connection..."
      );


      WiFi.disconnect();

      delay(1000);


      WiFi.begin(
        WIFI_SSID,
        WIFI_PASSWORD
      );


      attempts = 0;
    }
  }


  Serial.println();

  Serial.println(
    "WIFI CONNECTED!"
  );


  Serial.print(
    "ESP32 IP Address: "
  );

  Serial.println(
    WiFi.localIP()
  );


  Serial.print(
    "Signal Strength: "
  );

  Serial.print(
    WiFi.RSSI()
  );

  Serial.println(
    " dBm"
  );


  Serial.println(
    "=========================================="
  );

  Serial.println();
}


// =====================================================
// ROOT WEB PAGE
// =====================================================
void handleRoot() {

  String html = "";

  html += "<!DOCTYPE html>";

  html += "<html>";

  html += "<head>";

  html +=
    "<meta name='viewport' "
    "content='width=device-width,"
    "initial-scale=1'>";

  html +=
    "<title>ICAS Tank Monitor</title>";

  html += "</head>";

  html += "<body>";

  html += "<h1>";

  html += "ICAS Tank ";

  html += String(TANK_ID);

  html += "</h1>";


  html += "<p>";

  html +=
    "ESP32 Water Monitoring System";

  html += "</p>";


  html += "<p>";

  html +=
    "Use <b>/data</b> "
    "to get JSON sensor data.";

  html += "</p>";


  html += "</body>";

  html += "</html>";


  server.sendHeader(
    "Access-Control-Allow-Origin",
    "*"
  );


  server.send(
    200,
    "text/html",
    html
  );
}


// =====================================================
// JSON DATA API
// =====================================================
void handleData() {

  String json = "{";


  // ===================================================
  // TANK ID
  // ===================================================
  json += "\"tankId\":";

  json += String(
    TANK_ID
  );


  // ===================================================
  // pH
  // ===================================================
  json += ",\"ph\":";

  json += String(
    currentPH,
    2
  );


  json +=
    ",\"phStatus\":\"";

  json += phStatus;

  json += "\"";


  json +=
    ",\"phADC\":";

  json += String(
    currentPHADC,
    0
  );


  json +=
    ",\"phVoltage\":";

  json += String(
    currentPOVoltage,
    3
  );


  // ===================================================
  // TURBIDITY
  // ===================================================
  json +=
    ",\"turbidity\":";

  json += String(
    currentTurbidity,
    0
  );


  json +=
    ",\"turbidityVoltage\":";

  json += String(
    currentTurbidityVoltage,
    3
  );


  json +=
    ",\"turbidityStatus\":\"";

  json += turbidityStatus;

  json += "\"";


  // ===================================================
  // TEMPERATURE
  // ===================================================
  json +=
    ",\"temperature\":";

  json += String(
    currentTemperature,
    2
  );


  json +=
    ",\"temperatureStatus\":\"";

  json += temperatureStatus;

  json += "\"";


  // ===================================================
  // WATER LEVEL
  // ===================================================
  json +=
    ",\"distance\":";

  json += String(
    currentDistance,
    2
  );


  json +=
    ",\"waterLevelStatus\":\"";

  json += waterLevelStatus;

  json += "\"";


  // ===================================================
  // WIFI
  // ===================================================
  json +=
    ",\"wifiRSSI\":";

  json += String(
    WiFi.RSSI()
  );


  json += "}";


  // Allow Flutter / browser access
  server.sendHeader(
    "Access-Control-Allow-Origin",
    "*"
  );


  server.send(
    200,
    "application/json",
    json
  );
}


// =====================================================
// READ ALL SENSORS
// =====================================================
void readAllSensors() {

  Serial.println(
    "=========================================="
  );

  Serial.print(
    "            TANK "
  );

  Serial.println(
    TANK_ID
  );

  Serial.println(
    "=========================================="
  );

  Serial.println();


  readPH();


  // Allow web requests between sensors
  server.handleClient();


  readTurbidity();


  server.handleClient();


  readTemperature();


  server.handleClient();


  readUltrasonic();


  server.handleClient();


  Serial.println(
    "=========================================="
  );

  Serial.println();
}


// =====================================================
// FIRESTORE
//
// tanks/{tank}                         live snapshot, replaced in place
// tanks/{tank}/readings/{id}           one new document per Philippine hour
// tanks/{tank}/research_collections/   00:00, 08:00 and 16:00 PHT only,
//                                      23 Nov 2026 through 6 Dec 2026
//
// History documents are created once. HTTP 409 means that hour already
// exists, so the stored measurement is left as it is. Missed hours are
// not backfilled.
// =====================================================
void publishFirestore() {

  if (WiFi.status() != WL_CONNECTED) return;

  if (
    millis() - lastFirestorePublishMs
    < FIRESTORE_MIN_INTERVAL_MS
  ) {
    return;
  }

  lastFirestorePublishMs = millis();

  String uuid = String("live_") + TANK_ID_STR;
  String body = firestoreDocumentBody(uuid, "live", 0);

  if (body.length() == 0) return;

  String path = String("tanks/") + TANK_ID_STR;
  int code = patchFirestoreDocument(path, body);

  Serial.print("Firestore live tanks/");
  Serial.print(TANK_ID_STR);
  Serial.print(": HTTP ");
  Serial.println(code);
}


// Creates one readings document for the current Philippine hour.
// Earlier hours are left untouched.
void logHourlyReading() {

  if (WiFi.status() != WL_CONNECTED) return;

  struct tm timeinfo;

  if (!currentLocalTime(&timeinfo)) return;

  int hourKey = hourKeyFrom(&timeinfo);

  if (hourKey == lastLoggedHourKey) return;

  if (
    lastHourlyAttemptMs != 0 &&
    millis() - lastHourlyAttemptMs < 60000UL
  ) {
    return;
  }

  lastHourlyAttemptMs = millis();

  String documentId = hourlyDocumentId(&timeinfo);
  String body = firestoreDocumentBody(documentId, "hourly", 0);

  if (body.length() == 0) return;

  String collection =
      String("tanks/") + TANK_ID_STR + "/readings";

  int code = createFirestoreDocument(
    collection,
    documentId,
    body
  );

  Serial.print("Firestore hourly ");
  Serial.print(documentId);
  Serial.print(": HTTP ");
  Serial.println(code);

  if ((code >= 200 && code < 300) || code == 409) {
    lastLoggedHourKey = hourKey;
  }
}


// Creates the 8-hour research document at 00:00, 08:00 and 16:00 PHT
// during 23 Nov 2026 through 6 Dec 2026. This is a second document,
// separate from the hourly reading for that same hour.
void logResearchCollection() {

  if (WiFi.status() != WL_CONNECTED) return;

  struct tm timeinfo;

  if (!currentLocalTime(&timeinfo)) return;

  if (!inResearchWindow(&timeinfo)) return;

  int hour = timeinfo.tm_hour;

  if (hour != 0 && hour != 8 && hour != 16) return;

  int hourKey = hourKeyFrom(&timeinfo);

  if (hourKey == lastLoggedResearchKey) return;

  if (
    lastResearchAttemptMs != 0 &&
    millis() - lastResearchAttemptMs < 60000UL
  ) {
    return;
  }

  lastResearchAttemptMs = millis();

  int collectionSlot = 1;

  if (hour == 8) collectionSlot = 2;
  if (hour == 16) collectionSlot = 3;

  String documentId = researchDocumentId(&timeinfo);
  String body = firestoreDocumentBody(
    documentId,
    "research_8h",
    collectionSlot
  );

  if (body.length() == 0) return;

  String collection =
      String("tanks/") + TANK_ID_STR + "/research_collections";

  int code = createFirestoreDocument(
    collection,
    documentId,
    body
  );

  Serial.print("Firestore research ");
  Serial.print(documentId);
  Serial.print(": HTTP ");
  Serial.println(code);

  if ((code >= 200 && code < 300) || code == 409) {
    lastLoggedResearchKey = hourKey;
  }
}


bool currentLocalTime(struct tm* timeinfo) {

  time_t now = time(nullptr);

  if (now < 1600000000) return false;

  localtime_r(&now, timeinfo);

  return true;
}


int hourKeyFrom(struct tm* timeinfo) {

  return (timeinfo->tm_year + 1900) * 1000000
      + (timeinfo->tm_mon + 1) * 10000
      + timeinfo->tm_mday * 100
      + timeinfo->tm_hour;
}


bool inResearchWindow(struct tm* timeinfo) {

  int ymd = (timeinfo->tm_year + 1900) * 10000
      + (timeinfo->tm_mon + 1) * 100
      + timeinfo->tm_mday;

  return ymd >= 20261123 && ymd <= 20261206;
}


String hourlyDocumentId(struct tm* timeinfo) {

  char buffer[40];

  snprintf(
    buffer,
    sizeof(buffer),
    "%s_hourly_%04d%02d%02dT%02d",
    TANK_ID_STR,
    timeinfo->tm_year + 1900,
    timeinfo->tm_mon + 1,
    timeinfo->tm_mday,
    timeinfo->tm_hour
  );

  return String(buffer);
}


String researchDocumentId(struct tm* timeinfo) {

  char buffer[44];

  snprintf(
    buffer,
    sizeof(buffer),
    "%s_research_%04d%02d%02dT%02d",
    TANK_ID_STR,
    timeinfo->tm_year + 1900,
    timeinfo->tm_mon + 1,
    timeinfo->tm_mday,
    timeinfo->tm_hour
  );

  return String(buffer);
}


String firestoreDocumentBody(
  const String& uuid,
  const char* recordKind,
  int collectionSlot
) {

  struct tm timeinfo;

  if (!currentLocalTime(&timeinfo)) return "";

  float temperature = currentTemperature;

  if (temperature == DEVICE_DISCONNECTED_C) {
    temperature = 0.0;
  }

  char stamp[24];

  strftime(
    stamp,
    sizeof(stamp),
    "%Y-%m-%dT%H:%M:%S",
    &timeinfo
  );

  String timestamp = String(stamp) + TIMESTAMP_OFFSET;

  String body =
      String("{\"fields\":{") +
      "\"ph\":{\"doubleValue\":" + jsonNumber(currentPH, 2) + "}," +
      "\"recorded_at\":{\"stringValue\":\"" + timestamp + "\"}," +
      "\"tank_id\":{\"stringValue\":\"" + TANK_ID_STR + "\"}," +
      "\"temperature\":{\"doubleValue\":" + jsonNumber(temperature, 2) + "}," +
      "\"turbidity\":{\"doubleValue\":" + jsonNumber(turbidityNtu(), 1) + "}," +
      "\"uuid\":{\"stringValue\":\"" + uuid + "\"}," +
      "\"water_level\":{\"doubleValue\":" + jsonNumber(waterLevelCm(), 1) + "}," +
      "\"device_id\":{\"stringValue\":\"" + DEVICE_ID_STR + "\"}," +
      "\"record_kind\":{\"stringValue\":\"" + recordKind + "\"}," +
      "\"timestamp\":{\"stringValue\":\"" + timestamp + "\"}";

  if (collectionSlot > 0) {
    body += ",\"collection_slot\":{\"integerValue\":\"";
    body += String(collectionSlot);
    body += "\"}";
  }

  if (strcmp(recordKind, "live") == 0) {
    body += ",\"history_path\":{\"stringValue\":\"tanks/";
    body += TANK_ID_STR;
    body += "/readings\"}";
    body += ",\"research_path\":{\"stringValue\":\"tanks/";
    body += TANK_ID_STR;
    body += "/research_collections\"}";
  }

  body += "}}";

  return body;
}


int createFirestoreDocument(
  const String& collectionPath,
  const String& documentId,
  const String& body
) {

  String url =
      String("https://firestore.googleapis.com/v1/projects/") +
      FIREBASE_PROJECT_ID +
      "/databases/(default)/documents/" +
      collectionPath +
      "?documentId=" +
      documentId +
      "&key=" +
      FIREBASE_API_KEY;

  HTTPClient http;

  http.begin(firestoreClient, url);
  http.setTimeout(8000);
  http.addHeader("Content-Type", "application/json");

  int code = http.POST(body);

  http.end();

  return code;
}


int patchFirestoreDocument(
  const String& documentPath,
  const String& body
) {

  String url =
      String("https://firestore.googleapis.com/v1/projects/") +
      FIREBASE_PROJECT_ID +
      "/databases/(default)/documents/" +
      documentPath +
      "?key=" +
      FIREBASE_API_KEY;

  HTTPClient http;

  http.begin(firestoreClient, url);
  http.setTimeout(8000);
  http.addHeader("Content-Type", "application/json");

  int code = http.PATCH(body);

  http.end();

  return code;
}


float turbidityNtu() {

  float ntu =
      (4095.0 - currentTurbidity)
      * (80.0 / 4095.0);

  if (ntu < 0) ntu = 0;

  return ntu;
}


float waterLevelCm() {

  if (currentDistance < 0) return 0.0;

  float level = TANK_HEIGHT_CM - currentDistance;

  if (level < 0) level = 0;

  return level;
}


String jsonNumber(float value, int decimals) {
  return String(value, decimals);
}


String isoTimestamp() {

  struct tm timeinfo;

  if (!currentLocalTime(&timeinfo)) return "";

  char buffer[24];

  strftime(
    buffer,
    sizeof(buffer),
    "%Y-%m-%dT%H:%M:%S",
    &timeinfo
  );

  return String(buffer) + TIMESTAMP_OFFSET;
}


// =====================================================
// pH SENSOR
// =====================================================
void readPH() {

  long totalADC = 0;


  // ===================================================
  // TAKE 30 ADC READINGS
  // ===================================================
  for (
    int i = 0;
    i < 30;
    i++
  ) {

    totalADC +=
        analogRead(
          PH_PIN
        );

    delay(10);
  }


  // ===================================================
  // AVERAGE ADC
  // ===================================================
  float adc =
      totalADC
      / 30.0;


  // Save ADC
  currentPHADC = adc;


  // ===================================================
  // ADC TO ESP32 GPIO VOLTAGE
  // ===================================================
  float gpioVoltage =
      adc
      * (3.3 / 4095.0);


  currentPHGPIOVoltage =
      gpioVoltage;


  // ===================================================
  // RESTORE ORIGINAL SENSOR OUTPUT
  // BEFORE 20K + 20K DIVIDER
  // ===================================================
  float poVoltage =
      gpioVoltage
      * DIVIDER_RATIO;


  currentPOVoltage =
      poVoltage;


  // ===================================================
  // CALCULATE pH
  // ===================================================
  float phValue =
      (
        PH_SLOPE
        * poVoltage
      )
      + PH_INTERCEPT;


  currentPH =
      phValue;


  // ===================================================
  // pH STATUS
  // ===================================================
  if (
    phValue
    < PH_MIN
  ) {

    phStatus =
        "LOW";

  }

  else if (
    phValue
    > PH_MAX
  ) {

    phStatus =
        "HIGH";

  }

  else {

    phStatus =
        "NORMAL";
  }


  // ===================================================
  // SERIAL DISPLAY
  // ===================================================
  Serial.println(
    "[ pH SENSOR ]"
  );


  Serial.print(
    "ADC: "
  );

  Serial.print(
    adc,
    0
  );


  Serial.print(
    " | GPIO34: "
  );

  Serial.print(
    gpioVoltage,
    3
  );

  Serial.print(
    " V"
  );


  Serial.print(
    " | Po: "
  );

  Serial.print(
    poVoltage,
    3
  );

  Serial.print(
    " V"
  );


  Serial.print(
    " | pH: "
  );

  Serial.println(
    phValue,
    2
  );


  Serial.print(
    "INDICATION: "
  );


  if (
    phValue
    < PH_MIN
  ) {

    Serial.println(
      "WARNING - pH TOO LOW"
    );

    Serial.println(
      "STATUS: UNSAFE / BELOW TARGET RANGE"
    );

  }

  else if (
    phValue
    > PH_MAX
  ) {

    Serial.println(
      "WARNING - pH TOO HIGH"
    );

    Serial.println(
      "STATUS: UNSAFE / ABOVE TARGET RANGE"
    );

  }

  else {

    Serial.println(
      "NORMAL - SAFE FOR CRAYFISH"
    );

    Serial.println(
      "STATUS: pH IS WITHIN TARGET RANGE"
    );
  }


  Serial.println();
}


// =====================================================
// TURBIDITY SENSOR
// =====================================================
void readTurbidity() {

  long totalADC = 0;


  // ===================================================
  // TAKE 20 ADC READINGS
  // ===================================================
  for (
    int i = 0;
    i < 20;
    i++
  ) {

    totalADC +=
        analogRead(
          TURBIDITY_PIN
        );

    delay(5);
  }


  // ===================================================
  // AVERAGE ADC
  // ===================================================
  float rawValue =
      totalADC
      / 20.0;


  currentTurbidity =
      rawValue;


  // ===================================================
  // ADC TO ESP32 VOLTAGE
  // ===================================================
  float gpioVoltage =
      rawValue
      * (3.3 / 4095.0);


  // ===================================================
  // ORIGINAL SENSOR OUTPUT
  // ===================================================
  float sensorVoltage =
      gpioVoltage
      * DIVIDER_RATIO;


  currentTurbidityVoltage =
      sensorVoltage;


  // ===================================================
  // TURBIDITY STATUS
  // ===================================================
  if (
    rawValue
    >= TURBIDITY_THRESHOLD
  ) {

    turbidityStatus =
        "CLEAN";

  }

  else {

    turbidityStatus =
        "DIRTY";
  }


  // ===================================================
  // SERIAL DISPLAY
  // ===================================================
  Serial.println(
    "[ TURBIDITY SENSOR ]"
  );


  Serial.print(
    "ADC: "
  );

  Serial.print(
    rawValue,
    0
  );


  Serial.print(
    " | GPIO35: "
  );

  Serial.print(
    gpioVoltage,
    3
  );


  Serial.print(
    " V | Sensor Output: "
  );

  Serial.print(
    sensorVoltage,
    3
  );

  Serial.println(
    " V"
  );


  Serial.print(
    "INDICATION: "
  );


  if (
    rawValue
    >= TURBIDITY_THRESHOLD
  ) {

    Serial.println(
      "CLEAN WATER"
    );

  }

  else {

    Serial.println(
      "DIRTY WATER"
    );
  }


  Serial.println();
}


// =====================================================
// TEMPERATURE SENSOR
// =====================================================
void readTemperature() {

  sensors.requestTemperatures();


  float temperatureC =
      sensors.getTempCByIndex(
        0
      );


  Serial.println(
    "[ WATER TEMPERATURE ]"
  );


  // ===================================================
  // SENSOR ERROR
  // ===================================================
  if (
    temperatureC
    == DEVICE_DISCONNECTED_C
  ) {

    currentTemperature =
        -127.0;

    temperatureStatus =
        "ERROR";


    Serial.println(
      "ERROR: DS18B20 NOT DETECTED"
    );

  }

  else {

    currentTemperature =
        temperatureC;


    // =================================================
    // TEMPERATURE STATUS
    // =================================================
    if (
      temperatureC
      < TEMP_MIN
    ) {

      temperatureStatus =
          "COLD";

    }

    else if (
      temperatureC
      <= TEMP_MAX
    ) {

      temperatureStatus =
          "NORMAL";

    }

    else {

      temperatureStatus =
          "HOT";
    }


    // =================================================
    // SERIAL DISPLAY
    // =================================================
    Serial.print(
      "Temperature: "
    );

    Serial.print(
      temperatureC,
      2
    );

    Serial.println(
      " C"
    );


    Serial.print(
      "INDICATION: "
    );


    if (
      temperatureC
      < TEMP_MIN
    ) {

      Serial.println(
        "COLD"
      );

    }

    else if (
      temperatureC
      <= TEMP_MAX
    ) {

      Serial.println(
        "NORMAL"
      );

    }

    else {

      Serial.println(
        "HOT"
      );
    }
  }


  Serial.println();
}


// =====================================================
// HC-SR04 WATER LEVEL / DISTANCE
// =====================================================
void readUltrasonic() {

  Serial.println(
    "[ WATER LEVEL / DISTANCE ]"
  );


  // ===================================================
  // SEND ULTRASONIC PULSE
  // ===================================================
  digitalWrite(
    TRIG_PIN,
    LOW
  );

  delayMicroseconds(
    2
  );


  digitalWrite(
    TRIG_PIN,
    HIGH
  );

  delayMicroseconds(
    10
  );


  digitalWrite(
    TRIG_PIN,
    LOW
  );


  // ===================================================
  // READ ECHO
  // ===================================================
  duration =
      pulseIn(
        ECHO_PIN,
        HIGH,
        30000
      );


  // ===================================================
  // CHECK READING
  // ===================================================
  if (
    duration
    == 0
  ) {

    currentDistance =
        -1.0;

    waterLevelStatus =
        "OUT_OF_RANGE";


    Serial.println(
      "INDICATION: NO OBJECT / OUT OF RANGE"
    );

  }

  else {

    // =================================================
    // CALCULATE DISTANCE
    // =================================================
    float distanceCm =
        (
          duration
          * 0.0343
        )
        / 2.0;


    currentDistance =
        distanceCm;


    waterLevelStatus =
        "DETECTED";


    Serial.print(
      "Distance: "
    );

    Serial.print(
      distanceCm,
      2
    );

    Serial.println(
      " cm"
    );


    Serial.println(
      "INDICATION: WATER LEVEL DETECTED"
    );
  }


  Serial.println();
}
