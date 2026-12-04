/*
 * ADC.h
 *
 * Created: 26/11/2026 11.20.11
 *  Author: Micha
 */ 


#ifndef ADC_H_
#define ADC_H_

#include <avr/io.h>

void ADC_Init(void);
uint16_t ADC_Read(uint8_t channel);
uint16_t bank_voltage_dV(uint16_t adc);

#endif /* ADC_H_ */