; Angel Dance 
; пример crc №1
format PE GUI 4.0

; подключаем файл с макросами
include 'INCLUDE\win32a.inc'

	mov 	eax,crc1
	mov 	ecx,10h
	call	crcCheck	

	mov 	dword [intZN],eax ; Заносим CRC в ячейку памяти
	call 	int2str ; ф-ия преобразователь из int в string для 
			; корректного отображения на экране
	PUSH 	EAX
	invoke 	MessageBoxA,0,strZN,str2,64 ; вывод сообщения
; ключевая проверка EAX с CRC
	POP 	EAX
	cmp 	eax,0C3A602FAh	
	jnz 	go	; переход если CRC не совпадает
	invoke 	MessageBoxA,0,str1,str2,64 ; вывод сообщения
	jmp	goexit
go:
	invoke 	MessageBoxA,0,CRCError,str2,64 ; вывод сообщения
goexit:
	invoke  ExitProcess,0 ; выход из программы

proc crcCheck ; считаем CRC, на входе в EAX помешаем указательна блок данных
	      ; ECX = длинне блока
; блок проверки контрольной суммы
	mov 	edi,eax  ; указатель на начало кода
	mov 	ebx,0B239ADAFh ; произвольная константа
test_crc: ; убираем NOP они теперь нам не нужны
	mov 	eax,[edi] ; загружаем 4 байта в EAX
	xor	eax,ebx   ; Исключающее ИЛИ
	shl     ebx,1	
	xor 	ebx,eax   ;
	inc	edi
	loop	test_crc  ; Продолжаем пока ECX<>0
endp

proc int2str ; процедура переводит число в строку: 01 -> 31 ... 09 -> 39
	     ; 					   0A -> 41 ... 0F -> 46		
	push 	eax	   
	mov 	esi,strZN
	mov	ecx,4
cicl:
	mov 	ebx,hexx
	mov 	al,byte [intZN+ecx-1]
	mov 	dl,al
	and 	al,0f0h
	shr 	al,4
	xlatb           ; AL=hexx[Al]
	mov 	byte [esi],al
	inc 	esi
	mov 	al,dl
	and 	al,0fh
	xlatb
	mov 	byte [esi],al
	inc 	esi
	loop 	cicl	
	pop 	eax
	ret
endp

hexx     db '0','1','2','3','4','5','6','7','8','9','A','B','C','D','E','F'
intZN    db 04h dup (00h)
strZN    db 09h dup (00h)
crc1:
str1	 db 'CRC Test №1 Korochentsev',0
str2	 db 'Created by Angel Dance',0
CRCError db 'CRC ERROR! File infected or corrupted!',0

data import

 library kernel32,'KERNEL32.DLL',\
	 user32,'USER32.DLL'

 import kernel32,\
	ExitProcess,'ExitProcess'

 import user32,\
	MessageBoxA,'MessageBoxA'

end data
