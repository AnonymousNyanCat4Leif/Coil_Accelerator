/*
 * CFile1.c
 *
 * Created: 26/11/2026 11.01.56
 *  Author: Micha
 */ 


#include "USART.h"
#include <stdint.h>

#define TX_BUFFER_SIZE 64

static volatile uint8_t tx_buffer[TX_BUFFER_SIZE];
static volatile uint8_t tx_write = 0;
static volatile uint8_t tx_read = 0;

ISR(USART_UDRE_vect)
{
	if (tx_write != tx_read)
	{
		UDR = tx_buffer[tx_read];
		tx_read = (tx_read + 1) % TX_BUFFER_SIZE;
	}
	else
	{
		UCSRB &= ~(1 << UDRIE); // disable interrupt when buffer empty
	}
}


void USART_Init( unsigned int baud )
{
	/* Set TxD (PD1) as output*/
	DDRD |= (1 << PD1);
	/* Set baud rate */
	UBRRH = (unsigned char)(baud>>8);
	UBRRL = (unsigned char)baud;
	/* Enable transmitter */
	UCSRB = (1<<TXEN);
	/* Set frame format: 8data, 1stop bit (|(1<<USBS) for 2stop bit)*/
	UCSRC = (1<<URSEL)|(3<<UCSZ0);
	UCSRA |= (1 << U2X);					// Enable double speed mode for higher baud rate
}

uint8_t USART_Print(const uint8_t *data, uint8_t len)
{
	uint8_t free = (tx_read - tx_write - 1 + TX_BUFFER_SIZE) % TX_BUFFER_SIZE;
	uint8_t head = tx_write;
	
	if (len > free)
		return 0;
	
	for (uint8_t i = 0; i < len; i++)
	{
		uint8_t next_head = (head + 1) % TX_BUFFER_SIZE;
		
		tx_buffer[head] = data[i];
		head = next_head;
		
	}
	tx_write = head;
	UCSRB |= (1 << UDRIE); // enable UDRE interrupt to start sending
	return 1;
}

uint8_t USART_SendU16(uint8_t header, uint16_t value)
{
	uint8_t hi = value >> 8, lo = (uint8_t)value;
	uint8_t frame[4] = { header, hi, lo, (uint8_t)(header ^ hi ^ lo) };
	return USART_Print(frame, 4);
}