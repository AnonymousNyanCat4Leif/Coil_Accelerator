/*
 * PWM.c
 *
 * Created: 26/11/2026 11.19.20
 *  Author: Micha
 */ 


#include <avr/io.h>
#include "pwm.h"

void pwm_Init(void)
{
	// Set PD7 (OC2) as output
	DDRD |= (1<< PD7);
	
	// Set fast PWM mode (Mode 3)
	TCCR2 |= (1<< WGM21) | (1<< WGM20);
	
	// non-inverting
	TCCR2 |= (1<< COM21);
	
	// no prescaler -> PWM frequency = 31.25 kHz (CS21 for a prescaler of 8 and 3.9 kHz)
	TCCR2 |= (1<< CS20);
	
	// init motor
	OCR2 = 0;
}

void pwm_set_speed(uint8_t duty)
{
	// duty in [0; 255]
	OCR2 = duty;
}