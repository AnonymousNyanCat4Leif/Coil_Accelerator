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
#define ADC_NUM_CH 1
volatile uint16_t burst[BURST_N];
volatile uint8_t  burst_n  = 0;
volatile uint8_t  burst_on = 0;
volatile uint8_t  burst_ch = 0;

static const uint8_t adc_channel[ADC_NUM_CH] = { 3 };   // ADC pins to scan
static volatile uint16_t adc_value[ADC_NUM_CH];
static volatile uint8_t  adc_index = 0;

ISR(ADC_vect)
{
	if (burst_on)
	{
		// ADMUX still holds the channel that just finished converting
		if ((ADMUX & 0x1F) == burst_ch && burst_n < BURST_N)
		burst[burst_n++] = ADC;

		ADMUX = (ADMUX & 0xE0) | burst_ch;
	}
	else
	{	
		adc_value[adc_index] = ADC;                 // result of the finished conversion

		adc_index++;
		if (adc_index >= ADC_NUM_CH)
		adc_index = 0;

		ADMUX = (ADMUX & 0xE0) | adc_channel[adc_index];   // select next channel
	}
	ADCSRA |= (1 << ADSC);                              // start next conversion
}

void ADC_Init(void)
{
	ADMUX  = (1 << REFS0) | adc_channel[0];
	ADCSRA = (1 << ADEN)  |                     // enable ADC
	(1 << ADIE)  |                     // enable ADC interrupt
	(1 << ADPS2) | (1 << ADPS1);        // prescaler 64
	ADCSRA |= (1 << ADSC);                 // start the first conversion
}

uint16_t ADC_Get(uint8_t index)
{
	uint8_t sreg = SREG;
	cli();                                      // 16-bit read takes 2 instructions on an 8-bit CPU
	uint16_t v = adc_value[index];
	SREG = sreg;
	return v;
}

uint16_t bank_voltage_dV(uint16_t adc)
{
	uint32_t num = (uint32_t)adc * (VREF_MV / 100UL) * (R_TOP + R_BOT);
	uint32_t den = 1023UL * R_BOT;
	return (uint16_t)((num + den / 2) / den);
}