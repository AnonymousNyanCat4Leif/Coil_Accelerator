/*
 * ADC.c
 *
 * Created: 26/11/2026 11.20.02
 *  Author: Micha
 */ 

#include "adc.h"

#define VREF_MV 5000UL				// reference voltage in mV
#define R_TOP 470UL
#define R_BOT 18UL

void ADC_Init(void)
{
	ADMUX = 0;		// AVCC reference
	ADCSRA = (1 << ADEN) |		// Enables the ADC
	(1 << ADPS2) | (1 << ADPS1) | (1 << ADPS0);		// Sets prescaler to 128 -> ADC at 128 kHz
}

uint16_t ADC_Read(uint8_t channel)
{
	ADMUX = (ADMUX & 0xF0) | (channel & 0x0F);	// Select channel
	ADCSRA |= (1 << ADSC);						// Start conversion
	while (ADCSRA & (1 << ADSC));
	return ADCW;								// Return 10-bit result
}

uint16_t bank_voltage_dV(uint16_t adc)
{
	uint32_t num = (uint32_t)adc * (VREF_MV / 100UL) * (R_TOP + R_BOT);
	uint32_t den = 1023UL * R_BOT;
	return (uint16_t)((num + den / 2) / den);
}