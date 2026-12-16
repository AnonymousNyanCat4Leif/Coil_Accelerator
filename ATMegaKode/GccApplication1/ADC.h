/*
 * ADC.h
 *
 * Created: 26/11/2026 11.20.11
 *  Author: Micha
 */ 


#ifndef ADC_H_
#define ADC_H_

#include <avr/io.h>
#include <avr/interrupt.h>
#include <stdint.h>

// Index into the channel list in ADC.c (not the ADC pin number)
#define ADC_BANK1   0      // ADC0
#define ADC_SHUNT1  1      // ADC3

//setup for the burst measurement
#define BURST_N 24		// Number of samples
extern volatile uint16_t burst[BURST_N];
extern volatile uint8_t  burst_n, burst_on, burst_ch;


void     ADC_Init(void);
uint16_t ADC_Get(uint8_t index);   // latest 10-bit 
uint16_t bank_voltage_dV(uint16_t adc); // translate to acutal voltage for the cap bank


#endif /* ADC_H_ */