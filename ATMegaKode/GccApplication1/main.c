/*
 * GccApplication1.c
 *
 * Created: 26/11/2026 10.59.33
 * Author : Micha
 */ 

#define F_CPU 8000000UL
#define BAUD 57600
#define MYUBRR (F_CPU/8/BAUD - 1)

#include <avr/io.h>
#include <avr/interrupt.h>
#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#include "ADC.h"
#include "PWM.h"
#include "speed.h"
#include "USART.h"

typedef enum
{
	State_Safety,
	State_Charging,
	State_Ready,
	State_Fire,
	State_idle,
}States;

volatile States state = State_Safety;

typedef enum
{
	Stage1,
}Fire_Stages;

volatile Fire_Stages fire = Stage1;

volatile uint8_t pulse_active = 0;

void Pins_Init(void);

int main(void)
{
	USART_Init(MYUBRR);
	pwm_Init();
	ADC_Init();
	Pins_Init();
	speed_init();
	sei();
	
	uint16_t Bank1 = 0;					//The measurement on the first capacitor bank
	uint16_t vbank = 0;					//The voltage on the first capacitor bank
	uint8_t  burst_tx = 0;             //The amount of burst samples sent
	
	
    while (1) 
    {
		Bank1 = ADC_Get(0);
		
		if (!(PINC & (1 << PC0)))      // switch flipped -> always go safe
		{
			state = State_Safety;
		}

		
		switch(state)
		{
			case State_Safety:
				pwm_set_speed(0);							// stop charging
				PORTA |= (1 << PA7);						// Send PWM-Stop
				PORTD |= (1 << PD4);						//set the capacitor bank to discharge for safety 
				PORTB |= (1 << PB0);						//Safety LED is lit
				PORTB &= ~((1 << PB1) | (1 << PB2));		// turn off charging/ready LEDs
				if (PINC & (1 << PC0))
				{
					state = State_idle;
				}
				break;
			case State_idle:
				PORTD &= ~(1 << PD4);						//Stop the capacitor from discharging
				PORTB &= ~(1 << PB0);						//Turn off the safety LED
				if (!(PIND & (1 << PD2)) && !(PIND & (1 << PD6)))	//if both buttons are pressed start charging
				{
					state = State_Charging;
				}
				break;
			case State_Charging:
				PORTB |= (1 << PB1);						//Charging LED lit
				PORTA &= ~(1 << PA7);						// Stop sending PWM-stop
				pwm_set_speed(128);							//Start charging.
				if (Bank1 >= 823)							//if the capacitors are charged fully
				{
					state = State_Ready;
				}
				break;
			case State_Ready:
				PORTB &= ~(1 << PB1);
				PORTB |= (1 << PB2);						//change LEDs to signal that we are ready to fire
				if (Bank1 < 823)
				{
					PORTA &= ~(1 << PA7);
					pwm_set_speed(128);
				}else
				{
					pwm_set_speed(0);
					PORTA |= (1 << PA7);								
				}
				if (!(PIND & (1 << PD2)) && !(PIND & (1 << PD6)))	//if both buttons are pressed start firing
				{
					state = State_Fire;
				}
				break;
			case State_Fire:
				PORTB &= ~(1 << PB2);
				
				pwm_set_speed(0);
				PORTA |= (1 << PA7);
				
				
				
				if (!pulse_active)
				{
					if (USART_SendU16(HDR_MARK, 0))
					{
					pulse_active = 1;
					
					burst_ch = 3; // ADC pin 
					burst_n  = 0;      // empty the burst buffer
					burst_tx = 0;      // nothing sent yet
					burst_on = 1;      // ADC ISR starts recording

					PORTD |= (1 << PD5);    // Output HIGH

					TCNT0 = 0;
					OCR0  = 249;            // 250 counts = 2 ms
					TIFR |= (1 << OCF0);    // Clear flag

					TIMSK |= (1 << OCIE0);  // Enable compare interrupt

					TCCR0 = (1 << WGM01) | (1 << CS01) | (1 << CS00);    // CTC mode and a prescaler of 64
					}
				}
				break;
		}
				
		if (speed_is_ready())
		{
			uint32_t v = speed_get_velocity();
			if (USART_SendU16(HDR_SPEED, (uint16_t)v))   // mm/s, fits up to 65 m/s
			{
				speed_reset();
			}
		}				
		if (!burst_on && burst_tx < burst_n)
		{
			if (USART_SendU16(HDR_BURST, burst[burst_tx]))
			burst_tx++;                // only move on if the frame fit in the TX buffer
		}
		vbank = bank_voltage_dV(Bank1);
		USART_SendU16(HDR_BANK1, vbank);
		

    }
}

ISR(TIMER0_COMP_vect)
{
	PORTD &= ~(1 << PD5);   // Output LOW

	TCCR0 = 0;              // Stop timer
	TIMSK &= ~(1 << OCIE0);

	pulse_active = 0;
	state = State_idle;
	burst_on = 0; 
}

void Pins_Init(void)
{
	DDRD |= (1 << PD4);										//The safety output is set 
	DDRB |= (1 << PB0) | (1 << PB1) | (1 << PB2);			//The LEDs are sat as outputs 
	DDRC &= ~(1 << PC0);									//Safety switch sat as input
	PORTC |= (1 << PC0);									//Pull up resistor on Safety switch enabled
	DDRD &= ~((1 << PD2) | (1 << PD6));						//Trigger buttons as inputs 
	PORTD |= (1 << PD2) | (1 << PD6);						//Enable pull ups 
	DDRD |= (1 << PD5);										// set trigger output
	DDRA |= (1 << PA7);										// set PWM-Stop output
}

