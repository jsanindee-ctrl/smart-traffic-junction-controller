


.include "m328pdef.inc"

.equ YELLOW_TIME       = 2000
.equ NS_GREEN_TIME     = 7000
.equ EW_GREEN_TIME     = 7000
.equ ALL_RED_TIME      = 2000

; LDR
.equ DARK_THRESHOLD    = 300
.equ DARK_CONFIRM_TIME = 5000  ; Continuous darkness before night mode

; Night mode
.equ NIGHT_FLASH_TIME  = 500
.equ LIGHT_RETURN_TIME = 5000


.dseg

millisCounter:
    .byte 4

phaseStart:
    .byte 4

phaseDuration:
    .byte 4

pedRequest:
    .byte 1

nightLastToggle:
    .byte 4

brightStart:
    .byte 4

brightTiming:
    .byte 1

; Darkness confirmation state
darkStart:
    .byte 4
darkTiming:
    .byte 1



.cseg




.org 0x0000

    rjmp RESET




.org OC0Aaddr

    rjmp TIMER0_COMPA_ISR



RESET:

    ; --------------------------------------------------------
    ; STACK
    ; --------------------------------------------------------

    ldi r16, HIGH(RAMEND)
    out SPH, r16

    ldi r16, LOW(RAMEND)
    out SPL, r16


    ; --------------------------------------------------------
    ; CLEAR SRAM
    ; --------------------------------------------------------

    clr r16

    sts millisCounter, r16
    sts millisCounter+1, r16
    sts millisCounter+2, r16
    sts millisCounter+3, r16

    sts phaseStart, r16
    sts phaseStart+1, r16
    sts phaseStart+2, r16
    sts phaseStart+3, r16

    sts phaseDuration, r16
    sts phaseDuration+1, r16
    sts phaseDuration+2, r16
    sts phaseDuration+3, r16

    sts pedRequest, r16

    sts nightLastToggle, r16
    sts nightLastToggle+1, r16
    sts nightLastToggle+2, r16
    sts nightLastToggle+3, r16

    sts brightStart, r16
    sts brightStart+1, r16
    sts brightStart+2, r16
    sts brightStart+3, r16

    sts brightTiming, r16

    sts darkStart, r16
    sts darkStart+1, r16
    sts darkStart+2, r16
    sts darkStart+3, r16
    sts darkTiming, r16


    ; ========================================================
    ; PORT B
    ;
    ; PB0 = D8  = NS RED
    ; PB1 = D9  = NS YELLOW
    ; PB2 = D10 = NS GREEN
    ; PB3 = D11 = BUTTON 2 (INPUT, PULL-UP)
    ; ========================================================

    ldi r16, 0b00000111
    out DDRB, r16


    ; ========================================================
    ; PORT D
    ;
    ; PD2 = D2 = BUTTON
    ; PD3 = D3 = 7-SEG a
    ; PD4 = D4 = 7-SEG g
    ; PD5 = D5 = EW GREEN
    ; PD6 = D6 = EW YELLOW
    ; PD7 = D7 = EW RED
    ; ========================================================

    ldi r16, 0b11111000
    out DDRD, r16


  

    sbi PORTD, PD2
    sbi PORTB, PB3      ; D11 Button 2 pull-up


    ; ========================================================
    ; PORT C
    ;
    ; PC0 = A0 = LDR
    ; PC1 = A1 = segment b
    ; PC2 = A2 = segment c
    ; PC3 = A3 = segment d
    ; PC4 = A4 = segment e
    ; PC5 = A5 = segment f
    ; ========================================================

    ldi r16, 0b00111110
    out DDRC, r16


    ; ========================================================
    ; ADC CONFIGURATION
    ;
    ; ADC0 = A0
    ; Reference = AVCC
    ; Prescaler = 128
    ; ========================================================

    ldi r16, (1<<REFS0)
    sts ADMUX, r16

    ldi r16, (1<<ADEN) | (1<<ADPS2) | (1<<ADPS1) | (1<<ADPS0)
    sts ADCSRA, r16




    rcall TRAFFIC_OFF
    rcall DISPLAY_OFF


    ; ========================================================
    ; TIMER0
    ;
    ; 16 MHz
    ; Prescaler 64
    ; OCR0A = 249
    ; 1 ms interrupt
    ; ========================================================

    ldi r16, (1<<WGM01)
    out TCCR0A, r16

    ldi r16, 249
    out OCR0A, r16

    ldi r16, (1<<OCIE0A)
    sts TIMSK0, r16

    ldi r16, (1<<CS01) | (1<<CS00)
    out TCCR0B, r16


    ; ========================================================
    ; GLOBAL INTERRUPTS
    ; ========================================================

    sei


; ============================================================
; MAIN LOOP
; ============================================================

MAIN_LOOP:

    rcall RUN_NORMAL_TRAFFIC

    rjmp MAIN_LOOP


; ============================================================
; TIMER0 ISR
;
; 1 ms time base
; ============================================================

TIMER0_COMPA_ISR:

    push r16

    in r16, SREG
    push r16

    lds r16, millisCounter
    inc r16
    sts millisCounter, r16

    brne TIMER_ISR_DONE

    lds r16, millisCounter+1
    inc r16
    sts millisCounter+1, r16

    brne TIMER_ISR_DONE

    lds r16, millisCounter+2
    inc r16
    sts millisCounter+2, r16

    brne TIMER_ISR_DONE

    lds r16, millisCounter+3
    inc r16
    sts millisCounter+3, r16


TIMER_ISR_DONE:

    pop r16
    out SREG, r16

    pop r16

    reti


; ============================================================
; GET MILLIS
;
; r20 = LOW
; r21 = BYTE1
; r22 = BYTE2
; r23 = HIGH
; ============================================================

GET_MILLIS:

    cli

    lds r20, millisCounter
    lds r21, millisCounter+1
    lds r22, millisCounter+2
    lds r23, millisCounter+3

    sei

    ret


; ============================================================
; NORMAL TRAFFIC SEQUENCE
; ============================================================

RUN_NORMAL_TRAFFIC:

   

    rcall SET_ALL_RED

    rcall SET_NS_YELLOW


    rcall SET_NS_GREEN


    rcall SET_NS_YELLOW


    rcall CHECK_PED_REQUEST
    tst r16
    brne SKIP_NS_POST_PED_RED


    rcall SET_ALL_RED

SKIP_NS_POST_PED_RED:

    ; --------------------------------------------------------
    ; 6. EW YELLOW
    ; --------------------------------------------------------

    rcall SET_EW_YELLOW


    ; --------------------------------------------------------
    ; 7. EW GREEN
    ; --------------------------------------------------------

    rcall SET_EW_GREEN


    ; --------------------------------------------------------
    ; 8. EW YELLOW
    ; --------------------------------------------------------

    rcall SET_EW_YELLOW


    ; --------------------------------------------------------
    ; CHECK PEDESTRIAN REQUEST
    ; --------------------------------------------------------

    rcall CHECK_PED_REQUEST
    tst r16
    brne SKIP_EW_POST_PED_RED



    rcall SET_ALL_RED

SKIP_EW_POST_PED_RED:
    ret


; ============================================================
; CHECK PEDESTRIAN REQUEST
; ============================================================

CHECK_PED_REQUEST:

    lds r16, pedRequest
    tst r16
    breq NO_PED_REQUEST

    ; Clear request before countdown
    clr r16
    sts pedRequest, r16


    rcall PEDESTRIAN_CROSSING

    ldi r16, 1
    ret

NO_PED_REQUEST:
   
    clr r16
    ret


; ============================================================
; RUN PHASE
;
; Checks:
; 1. Button
; 2. LDR
; 3. Timing
; ============================================================

RUN_PHASE:

    ; --------------------------------------------------------
    ; Save duration
    ; --------------------------------------------------------

    sts phaseDuration, r16
    sts phaseDuration+1, r17
    sts phaseDuration+2, r18
    sts phaseDuration+3, r19


    ; --------------------------------------------------------
    ; Save start time
    ; --------------------------------------------------------

    rcall GET_MILLIS

    sts phaseStart, r20
    sts phaseStart+1, r21
    sts phaseStart+2, r22
    sts phaseStart+3, r23


PHASE_LOOP:


    rcall CHECK_BUTTON

    rcall CHECK_LDR

    rcall GET_MILLIS


    ; --------------------------------------------------------
    ; elapsed = current - start
    ; --------------------------------------------------------

    lds r16, phaseStart

    sub r20, r16

    lds r16, phaseStart+1

    sbc r21, r16

    lds r16, phaseStart+2

    sbc r22, r16

    lds r16, phaseStart+3

    sbc r23, r16


    ; --------------------------------------------------------
    ; Load duration
    ; --------------------------------------------------------

    lds r24, phaseDuration
    lds r25, phaseDuration+1
    lds r26, phaseDuration+2
    lds r27, phaseDuration+3


    ; --------------------------------------------------------
    ; Compare
    ; --------------------------------------------------------

    cp r20, r24
    cpc r21, r25
    cpc r22, r26
    cpc r23, r27


    ; IMPORTANT:
    ; If elapsed < duration, go back to phase loop.
    ;
    ; Use local branch + RJMP to avoid
    ; "Relative branch out of reach".
    ; --------------------------------------------------------

    brsh PHASE_FINISHED

    rjmp PHASE_LOOP


PHASE_FINISHED:

    ret



CHECK_BUTTON:
    ; D2 / PD2: active LOW
    sbis PIND, PD2
    rjmp BUTTON_PRESSED

    ; D11 / PB3: active LOW
    sbis PINB, PB3
    rjmp BUTTON_PRESSED

    ret

BUTTON_PRESSED:
    ldi r16, 1
    sts pedRequest, r16
    ret




CHECK_LDR:

    rcall READ_ADC

    ; ADC < threshold means darkness (as in original code).
    ldi r26, LOW(DARK_THRESHOLD)
    ldi r27, HIGH(DARK_THRESHOLD)
    cp r24, r26
    cpc r25, r27
    brsh LDR_LIGHT
    rjmp LDR_DARK

LDR_LIGHT:
    ; Bright again before 5 seconds: cancel dark confirmation.
    clr r16
    sts darkTiming, r16
    ret

LDR_DARK:
    ; First dark sample: record start, continue normal traffic.
    lds r16, darkTiming
    tst r16
    brne DARK_TIMER_RUNNING

    ldi r16, 1
    sts darkTiming, r16
    rcall GET_MILLIS
    sts darkStart, r20
    sts darkStart+1, r21
    sts darkStart+2, r22
    sts darkStart+3, r23
    ret

DARK_TIMER_RUNNING:
    ; elapsed = millisCounter - darkStart (32-bit unsigned)
    rcall GET_MILLIS
    lds r16, darkStart
    sub r20, r16
    lds r16, darkStart+1
    sbc r21, r16
    lds r16, darkStart+2
    sbc r22, r16
    lds r16, darkStart+3
    sbc r23, r16

    ; Enter night mode only after 5000 ms continuous darkness.
    ldi r24, LOW(DARK_CONFIRM_TIME)
    ldi r25, HIGH(DARK_CONFIRM_TIME)
    clr r26
    clr r27
    cp r20, r24
    cpc r21, r25
    cpc r22, r26
    cpc r23, r27
    brsh DARK_CONFIRMED
    ret

DARK_CONFIRMED:
    ; Reset confirmation for the next dark event.
    clr r16
    sts darkTiming, r16

    ; Existing night-mode blink / bright-exit logic is unchanged.
    rcall NIGHT_MODE

    ; Restart the entire normal traffic sequence safely.
    ; CHECK_LDR was called inside RUN_PHASE, which itself
    ; was called inside a SET_* phase routine. A plain
    ; JMP MAIN_LOOP would leave those return addresses
    ; on the stack. Restore the stack pointer first.
    cli
    ldi r16, HIGH(RAMEND)
    out SPH, r16
    ldi r16, LOW(RAMEND)
    out SPL, r16

    ; Clear any pending pedestrian request from before night.
    clr r16
    sts pedRequest, r16

    ; Both red LEDs on immediately: no all-off gap.
    rcall TRAFFIC_OFF
    sbi PORTB, PB0       ; NS red, D8
    sbi PORTD, PD7       ; EW red, D7

    sei
    jmp MAIN_LOOP       ; Starts SET_ALL_RED (2 s)


; ============================================================
; READ ADC
;
; Returns:
;
; r24 = ADC LOW
; r25 = ADC HIGH
; ============================================================

READ_ADC:

    ; Start conversion

    lds r16, ADCSRA

    ori r16, (1<<ADSC)

    sts ADCSRA, r16


ADC_WAIT:

    lds r16, ADCSRA

    sbrc r16, ADSC

    rjmp ADC_WAIT


    ; ADCL first

    lds r24, ADCL
    lds r25, ADCH

    ret


; ============================================================
; NIGHT MODE
;
; Yellow LEDs flash:
;
; ON  = 500 ms
; OFF = 500 ms
;
; Light must stay above threshold for 5 seconds.
;
; IMPORTANT FIX:
;
; When 5 seconds is completed, this routine RETURNS.
; It does NOT go back to NIGHT_LOOP.
; ============================================================

NIGHT_MODE:

    ; --------------------------------------------------------
    ; Turn all traffic lights OFF
    ; --------------------------------------------------------

    rcall TRAFFIC_OFF

    rcall DISPLAY_OFF


    ; --------------------------------------------------------
    ; Clear bright timing flag
    ; --------------------------------------------------------

    clr r16

    sts brightTiming, r16


    ; --------------------------------------------------------
    ; Save initial toggle time
    ; --------------------------------------------------------

    rcall GET_MILLIS

    sts nightLastToggle, r20
    sts nightLastToggle+1, r21
    sts nightLastToggle+2, r22
    sts nightLastToggle+3, r23


    ; --------------------------------------------------------
    ; Start yellow LEDs ON
    ; --------------------------------------------------------

    rcall NIGHT_YELLOW_ON


; ============================================================
; NIGHT LOOP
; ============================================================

NIGHT_LOOP:

    ; --------------------------------------------------------
    ; Read LDR
    ; --------------------------------------------------------

    rcall READ_ADC


    ; --------------------------------------------------------
    ; Compare ADC with dark threshold
    ; --------------------------------------------------------

    ldi r26, LOW(DARK_THRESHOLD)
    ldi r27, HIGH(DARK_THRESHOLD)

    cp r24, r26
    cpc r25, r27


    ; --------------------------------------------------------
    ; ADC >= threshold
    ; = LIGHT
    ; --------------------------------------------------------

    brsh NIGHT_LIGHT

    ; --------------------------------------------------------
    ; ADC < threshold
    ; = DARK
    ; --------------------------------------------------------

    rjmp NIGHT_DARK


; ============================================================
; LIGHT DETECTED
; ============================================================

NIGHT_LIGHT:

    ; --------------------------------------------------------
    ; Check whether light has stayed bright for 5 seconds.
    ;
    ; CHECK_BRIGHT_TIME:
    ;
    ; r16 = 0 -> 5 sec NOT complete
    ; r16 = 1 -> 5 sec COMPLETE
    ; --------------------------------------------------------

    rcall CHECK_BRIGHT_TIME

    tst r16

    breq NIGHT_KEEP_FLASHING


  

    rcall NIGHT_YELLOW_OFF

    clr r16

    sts brightTiming, r16

    ret


; ============================================================
; DARK AGAIN
; ============================================================

NIGHT_DARK:


    clr r16

    sts brightTiming, r16


NIGHT_KEEP_FLASHING:

    ; --------------------------------------------------------
    ; Check yellow flashing timer
    ; --------------------------------------------------------

    rcall NIGHT_FLASH_CHECK

    rjmp NIGHT_LOOP


; ============================================================
; CHECK BRIGHT LIGHT TIMER
;
; Returns:
;
; r16 = 0 -> not ready
; r16 = 1 -> 5 seconds completed
; ============================================================

CHECK_BRIGHT_TIME:

    lds r16, brightTiming

    tst r16

    brne BRIGHT_TIMER_RUNNING


    ; --------------------------------------------------------
    ; Start 5-second timer
    ; --------------------------------------------------------

    ldi r16, 1

    sts brightTiming, r16

    rcall GET_MILLIS

    sts brightStart, r20
    sts brightStart+1, r21
    sts brightStart+2, r22
    sts brightStart+3, r23


    ; Not ready yet

    clr r16

    ret


; ============================================================
; BRIGHT TIMER RUNNING
; ============================================================

BRIGHT_TIMER_RUNNING:

    rcall GET_MILLIS


    ; --------------------------------------------------------
    ; elapsed = current - brightStart
    ; --------------------------------------------------------

    lds r16, brightStart

    sub r20, r16

    lds r16, brightStart+1

    sbc r21, r16

    lds r16, brightStart+2

    sbc r22, r16

    lds r16, brightStart+3

    sbc r23, r16


    ; --------------------------------------------------------
    ; Compare with 5000 ms
    ; --------------------------------------------------------

    ldi r24, LOW(LIGHT_RETURN_TIME)
    ldi r25, HIGH(LIGHT_RETURN_TIME)

    clr r26
    clr r27

    cp r20, r24
    cpc r21, r25
    cpc r22, r26
    cpc r23, r27


    ; If elapsed < 5000
    ; return 0.
    ;
    ; Use local branch.
    ; --------------------------------------------------------

    brsh BRIGHT_READY

    clr r16

    ret


BRIGHT_READY:

    ; --------------------------------------------------------
    ; 5 seconds completed
    ; --------------------------------------------------------

    ldi r16, 1

    ret


; ============================================================
; NIGHT FLASH CHECK
;
; Toggle yellow every 500 ms.
; ============================================================

NIGHT_FLASH_CHECK:

    rcall GET_MILLIS


    ; --------------------------------------------------------
    ; elapsed = current - lastToggle
    ; --------------------------------------------------------

    lds r16, nightLastToggle

    sub r20, r16

    lds r16, nightLastToggle+1

    sbc r21, r16

    lds r16, nightLastToggle+2

    sbc r22, r16

    lds r16, nightLastToggle+3

    sbc r23, r16


    ; --------------------------------------------------------
    ; Compare with 500 ms
    ; --------------------------------------------------------

    ldi r24, LOW(NIGHT_FLASH_TIME)
    ldi r25, HIGH(NIGHT_FLASH_TIME)

    clr r26
    clr r27

    cp r20, r24
    cpc r21, r25
    cpc r22, r26
    cpc r23, r27


    ; If elapsed < 500:
    ; return without toggling.
    ; --------------------------------------------------------

    brsh FLASH_TIME_REACHED

    ret


FLASH_TIME_REACHED:

    ; --------------------------------------------------------
    ; Save current time
    ; --------------------------------------------------------

    rcall GET_MILLIS

    sts nightLastToggle, r20
    sts nightLastToggle+1, r21
    sts nightLastToggle+2, r22
    sts nightLastToggle+3, r23


    ; --------------------------------------------------------
    ; Toggle NS yellow
    ; --------------------------------------------------------

    in r16, PORTB

    ldi r17, (1<<PB1)

    eor r16, r17

    out PORTB, r16


    ; --------------------------------------------------------
    ; Toggle EW yellow
    ; --------------------------------------------------------

    in r16, PORTD

    ldi r17, (1<<PD6)

    eor r16, r17

    out PORTD, r16

    ret


; ============================================================
; NIGHT YELLOW ON
; ============================================================

NIGHT_YELLOW_ON:

    ; Turn vehicle RED/GREEN OFF

    cbi PORTB, PB0
    cbi PORTB, PB2

    cbi PORTD, PD5
    cbi PORTD, PD7


    ; Yellow ON

    sbi PORTB, PB1
    sbi PORTD, PD6

    ret


; ============================================================
; NIGHT YELLOW OFF
; ============================================================

NIGHT_YELLOW_OFF:

    cbi PORTB, PB1
    cbi PORTD, PD6

    ret


; ============================================================
; NORTH-SOUTH GREEN
; ============================================================

SET_NS_GREEN:

    rcall TRAFFIC_OFF


    ; EW RED ON

    sbi PORTD, PD7


    ; NS GREEN ON

    sbi PORTB, PB2


    ; Duration

    ldi r16, LOW(NS_GREEN_TIME)
    ldi r17, HIGH(NS_GREEN_TIME)
    ldi r18, BYTE3(NS_GREEN_TIME)
    ldi r19, BYTE4(NS_GREEN_TIME)

    rcall RUN_PHASE

    ret


; ============================================================
; NORTH-SOUTH YELLOW
; ============================================================

SET_NS_YELLOW:

    rcall TRAFFIC_OFF


    ; EW RED ON

    sbi PORTD, PD7


    ; NS YELLOW ON

    sbi PORTB, PB1


    ; Duration

    ldi r16, LOW(YELLOW_TIME)
    ldi r17, HIGH(YELLOW_TIME)
    ldi r18, BYTE3(YELLOW_TIME)
    ldi r19, BYTE4(YELLOW_TIME)

    rcall RUN_PHASE

    ret


; ============================================================
; EAST-WEST GREEN
; ============================================================

SET_EW_GREEN:

    rcall TRAFFIC_OFF


    ; NS RED ON

    sbi PORTB, PB0


    ; EW GREEN ON

    sbi PORTD, PD5


    ; Duration

    ldi r16, LOW(EW_GREEN_TIME)
    ldi r17, HIGH(EW_GREEN_TIME)
    ldi r18, BYTE3(EW_GREEN_TIME)
    ldi r19, BYTE4(EW_GREEN_TIME)

    rcall RUN_PHASE

    ret


; ============================================================
; EAST-WEST YELLOW
; ============================================================

SET_EW_YELLOW:

    rcall TRAFFIC_OFF


    ; NS RED ON

    sbi PORTB, PB0


    ; EW YELLOW ON

    sbi PORTD, PD6


    ; Duration

    ldi r16, LOW(YELLOW_TIME)
    ldi r17, HIGH(YELLOW_TIME)
    ldi r18, BYTE3(YELLOW_TIME)
    ldi r19, BYTE4(YELLOW_TIME)

    rcall RUN_PHASE

    ret


; ============================================================
; ALL RED
; ============================================================

SET_ALL_RED:

    rcall TRAFFIC_OFF


    ; NS RED

    sbi PORTB, PB0


    ; EW RED

    sbi PORTD, PD7


    ; Duration

    ldi r16, LOW(ALL_RED_TIME)
    ldi r17, HIGH(ALL_RED_TIME)
    ldi r18, BYTE3(ALL_RED_TIME)
    ldi r19, BYTE4(ALL_RED_TIME)

    rcall RUN_PHASE

    ret


; ============================================================
; PEDESTRIAN CROSSING
;
; 5
; 4
; 3
; 2
; 1
; 0
;
; DISPLAY OFF
;
; NO EXTRA ALL RED
; ============================================================

PEDESTRIAN_CROSSING:

    rcall TRAFFIC_OFF


    ; Both RED ON

    sbi PORTB, PB0
    sbi PORTD, PD7


    ; --------------------------------------------------------
    ; 5
    ; --------------------------------------------------------

    ldi r16, 5

    rcall DISPLAY_NUMBER

    rcall PED_DELAY_1SEC


    ; --------------------------------------------------------
    ; 4
    ; --------------------------------------------------------

    ldi r16, 4

    rcall DISPLAY_NUMBER

    rcall PED_DELAY_1SEC


    ; --------------------------------------------------------
    ; 3
    ; --------------------------------------------------------

    ldi r16, 3

    rcall DISPLAY_NUMBER

    rcall PED_DELAY_1SEC


    ; --------------------------------------------------------
    ; 2
    ; --------------------------------------------------------

    ldi r16, 2

    rcall DISPLAY_NUMBER

    rcall PED_DELAY_1SEC


    ; --------------------------------------------------------
    ; 1
    ; --------------------------------------------------------

    ldi r16, 1

    rcall DISPLAY_NUMBER

    rcall PED_DELAY_1SEC


    ; --------------------------------------------------------
    ; 0
    ; --------------------------------------------------------

    ldi r16, 0

    rcall DISPLAY_NUMBER

    rcall PED_DELAY_1SEC


    ; --------------------------------------------------------
    ; DISPLAY OFF
    ; --------------------------------------------------------

    rcall DISPLAY_OFF


    ; --------------------------------------------------------
    ; NO EXTRA ALL RED
    ; --------------------------------------------------------

    ret


; ============================================================
; PEDESTRIAN 1 SECOND DELAY
; ============================================================

PED_DELAY_1SEC:

    ldi r16, LOW(1000)
    ldi r17, HIGH(1000)

    ldi r18, 0
    ldi r19, 0

    rcall RUN_PHASE_NO_LDR

    ret


; ============================================================
; RUN PHASE WITHOUT LDR
;
; Used for pedestrian countdown.
; ============================================================

RUN_PHASE_NO_LDR:

    sts phaseDuration, r16
    sts phaseDuration+1, r17
    sts phaseDuration+2, r18
    sts phaseDuration+3, r19


    rcall GET_MILLIS

    sts phaseStart, r20
    sts phaseStart+1, r21
    sts phaseStart+2, r22
    sts phaseStart+3, r23


PED_PHASE_LOOP:

    rcall GET_MILLIS


    ; --------------------------------------------------------
    ; elapsed = current - start
    ; --------------------------------------------------------

    lds r16, phaseStart

    sub r20, r16

    lds r16, phaseStart+1

    sbc r21, r16

    lds r16, phaseStart+2

    sbc r22, r16

    lds r16, phaseStart+3

    sbc r23, r16


    ; --------------------------------------------------------
    ; Load duration
    ; --------------------------------------------------------

    lds r24, phaseDuration
    lds r25, phaseDuration+1
    lds r26, phaseDuration+2
    lds r27, phaseDuration+3


    ; --------------------------------------------------------
    ; Compare
    ; --------------------------------------------------------

    cp r20, r24
    cpc r21, r25
    cpc r22, r26
    cpc r23, r27


    ; Avoid branch range error

    brsh PED_PHASE_FINISHED

    rjmp PED_PHASE_LOOP


PED_PHASE_FINISHED:

    ret


; ============================================================
; DISPLAY NUMBER
;
; r16 = 0 to 5
;
; COMMON CATHODE
; HIGH = ON
; ============================================================

DISPLAY_NUMBER:

    rcall DISPLAY_OFF


    cpi r16, 0
    breq DISPLAY_0

    cpi r16, 1
    breq DISPLAY_1

    cpi r16, 2
    breq DISPLAY_2

    cpi r16, 3
    breq DISPLAY_3

    cpi r16, 4
    breq DISPLAY_4

    cpi r16, 5
    breq DISPLAY_5

    ret


; ============================================================
; DISPLAY 0
; ============================================================

DISPLAY_0:

    ; a = D3

    sbi PORTD, PD3

    ; b

    sbi PORTC, PC1

    ; c

    sbi PORTC, PC2

    ; d

    sbi PORTC, PC3

    ; e

    sbi PORTC, PC4

    ; f

    sbi PORTC, PC5

    ; g OFF

    cbi PORTD, PD4

    ret


; ============================================================
; DISPLAY 1
; ============================================================

DISPLAY_1:

    sbi PORTC, PC1
    sbi PORTC, PC2

    ret


; ============================================================
; DISPLAY 2
; ============================================================

DISPLAY_2:

    sbi PORTD, PD3

    sbi PORTC, PC1

    sbi PORTC, PC3

    sbi PORTC, PC4

    sbi PORTD, PD4

    ret


; ============================================================
; DISPLAY 3
; ============================================================

DISPLAY_3:

    sbi PORTD, PD3

    sbi PORTC, PC1

    sbi PORTC, PC2

    sbi PORTC, PC3

    sbi PORTD, PD4

    ret


; ============================================================
; DISPLAY 4
; ============================================================

DISPLAY_4:

    sbi PORTC, PC1

    sbi PORTC, PC2

    sbi PORTC, PC5

    sbi PORTD, PD4

    ret


; ============================================================
; DISPLAY 5
; ============================================================

DISPLAY_5:

    sbi PORTD, PD3

    sbi PORTC, PC2

    sbi PORTC, PC3

    sbi PORTC, PC5

    sbi PORTD, PD4

    ret


; ============================================================
; DISPLAY OFF
; ============================================================

DISPLAY_OFF:

    ; a

    cbi PORTD, PD3


    ; b

    cbi PORTC, PC1


    ; c

    cbi PORTC, PC2


    ; d

    cbi PORTC, PC3


    ; e

    cbi PORTC, PC4


    ; f

    cbi PORTC, PC5


    ; g

    cbi PORTD, PD4

    ret


; ============================================================
; TURN OFF ALL TRAFFIC LIGHTS
; ============================================================

TRAFFIC_OFF:

    ; NS

    cbi PORTB, PB0
    cbi PORTB, PB1
    cbi PORTB, PB2


    ; EW

    cbi PORTD, PD5
    cbi PORTD, PD6
    cbi PORTD, PD7

    ret

