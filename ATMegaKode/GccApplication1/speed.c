/*
 * speed.c
 *
 * Created: 26/11/2026 11.21.12
 *  Author: Mads
 */ 


#include <avr/io.h>
#include <avr/interrupt.h>
#include "Speed.h"
#include <stdint.h>

volatile uint16_t overflow_count = 0;
volatile uint32_t t_stamp[2];
volatile uint8_t  edge_count = 0;


#define SENSOR_distance_mm 20.6 //Distance between CNY70

void speed_init(void){	
	DDRD &= ~(1 << PD3); //Sets PD3 as inputs from CNY70
	
	TCCR1A = 0;
	TCNT1  = 0;
	TIMSK |= (1 << TOIE1);                    // overflow interrupt
	TCCR1B = (1 << CS11);                     // start timer, prescaler 8
	
	MCUCR |= (1 << ISC11) | (1 << ISC10); //Configures INT1 for rising edge
	
	GIFR   = (1 << INTF1);
	GICR |= (1 << INT1); //GICR mask register, enable INT1
}

ISR(TIMER1_OVF_vect)
{
	overflow_count++; //Counts the number om Timer1 overflows
}


ISR(INT1_vect) //Second CNY70 -> Stops measurement
{
	if (edge_count < 2)
	{
		uint16_t t = TCNT1;
		uint16_t o = overflow_count;
		if ((TIFR & (1 << TOV1)) && t < 0x8000)   // wrapped just now, overflow ISR not run yet
		o++;
		t_stamp[edge_count] = ((uint32_t)o << 16) | t;
		edge_count++;
	}	
}

uint8_t speed_is_ready(void)
{
	return edge_count >= 2;
}

// Speed in mm/s, 0 if the interval was invalid
uint32_t speed_get_velocity(void)
{
	uint32_t dt = t_stamp[1] - t_stamp[0];   // wraps correctly
	if (dt == 0) return 0;
	return (SENSOR_distance_mm * 1000000UL) / dt;
}

void speed_reset(void)
{
	edge_count = 0;                          // allows the next measurement
}
