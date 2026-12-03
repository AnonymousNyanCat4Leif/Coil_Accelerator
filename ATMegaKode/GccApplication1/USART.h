/*
 * IncFile1.h
 *
 * Created: 26/11/2026 11.02.15
 *  Author: Micha
 */ 


#ifndef USART_H_
#define USART_H_

#include <avr/interrupt.h>
#include <avr/io.h>

void USART_Init(unsigned int ubrr_value);
uint8_t USART_Print(const uint8_t *data, uint8_t len);
uint8_t USART_SendU16(uint16_t value);

int USART_Receive(void);

#endif /* USART_H_ */