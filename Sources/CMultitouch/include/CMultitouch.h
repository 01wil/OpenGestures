// SPDX-License-Identifier: GPL-3.0-or-later
#include <CoreFoundation/CoreFoundation.h>
#include <stdbool.h>
typedef struct { float x, y; } MTPoint;
typedef struct { MTPoint position, velocity; } MTVector;
typedef struct {
  int frame; double timestamp; int identifier; int state; int fingerId; int handId;
  MTVector normalized; float size; int zero1; float angle; float majorAxis; float minorAxis;
  MTVector absolute; int zero2[2]; float density;
} MTTouch;
typedef void *MTDeviceRef;
typedef int (*MTContactCallbackFunction)(MTDeviceRef, const MTTouch *, int, double, int);
CFMutableArrayRef MTDeviceCreateList(void);
void MTRegisterContactFrameCallback(MTDeviceRef, MTContactCallbackFunction);
void MTDeviceStart(MTDeviceRef, int);
void MTDeviceStop(MTDeviceRef);
bool MTDeviceIsBuiltIn(MTDeviceRef);

// Haptic actuator (used directly: NSHapticFeedbackManager is a no-op in an accessory app).
typedef void *MTActuatorRef;
MTActuatorRef MTActuatorCreateFromDeviceID(uint64_t deviceID);
int32_t MTActuatorOpen(MTActuatorRef actuator);
int32_t MTActuatorActuate(MTActuatorRef actuator, int32_t actuationID, uint32_t unknown1, float unknown2, float unknown3);
int32_t MTActuatorClose(MTActuatorRef actuator);
int32_t MTDeviceGetDeviceID(MTDeviceRef device, uint64_t *deviceID);
