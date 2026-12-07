/* Copyright 2023 The MathWorks, Inc. */
#ifndef EXAMPLE_H
#define EXAMPLE_H
#include "rtwtypes.h"
#ifdef __cplusplus
extern "C" {
    #endif
    void stepFunctionDHT11Sensor(float * Temperature,int size_vector_1);
    void setupFunctionDHT11Sensor();
    #ifdef __cplusplus
}
#endif
#endif