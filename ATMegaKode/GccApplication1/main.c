/*
 * GccApplication1.c
 *
 * Created: 26/11/2026 10.59.33
 * Author : Micha
 */ 

#include <avr/io.h>
#include <avr/interrupt.h>
#include <stdio.h>
#include <stdlib.h>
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



int main(void)
{
	USART_Init();
	pwm_Init();
	ADC_Init();
	Pins_Init();
	sei();
	
	uint8_t Bank1 = 0;					//The voltage on the first capacitor bank
	uint8_t shunt1 = 0;					//The voltage on the first coil
	
	
    while (1) 
    {
		Bank1 = ADC_Read(0);
		shunt1 = ADC_Read(3);
		
		switch(state)
		{
			case State_Safety:
				PORTD |= (1 << PD4);						//set the capacitor bank to discharge for safety 
				PORTB |= (1 << PB0);						//Safety LED is lit
				if (PINC & (1 << PC0))
				{
					sate = State_idle;
				}
			case State_idle;
				PORTD &= ~(1 << PD4);						//Stop the capacitor from discharging
				PORTB &= ~(1 << PB0);						//Turn off the safety LED
				if (!(PIND & (1 << PD2)) && !(PIND & (1 << PD6)))	//if both buttons are pressed start charging
				{
					state = State_Charging;
				}
			case State_Charging:
				PORTB |= (1 << PB1);						//Charging LED lit
				pwm_set_speed(50);							//Start charging.
				if (Bank1 >= 1015)							//if the capacitors are charged fully
				{
					state = State_Ready;
				}
			case State_Ready:
				PORTB &= ~(1 << PB1);
				PORTB |= (1 << PB2);						//change LEDs to signal that we are ready to fire
				if (Bank1 < 1015)
				{
					pwm_set_speed(50);
				}else
				{
					pwm_set_speed(0);	
				}
				if (!(PIND & (1 << PD2)) && !(PIND & (1 << PD6)))	//if both buttons are pressed start firing
				{
					state = State_Fire;
				}
			case State_Fire:
				// timer to turn off the coil inserted here
		}
				
    }
}


int Pins_Init()
{
	DDRD |= (1 << PD4);										//The safety output is set 
	DDRB |= (1 << PB0) | (1 << PB1) | (1 << PB2);			//The LEDs are sat as outputs 
	DDRC &= ~(1 << PC0);									//Safety switch sat as input
	DDRD &= ~((1 << PD2) | (1 << PD6));						//Trigger buttons as inputs 
	PORTD |= (1 << PD2) | (1 << PD6);						//Enable pull ups 
}

