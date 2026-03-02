# 1 "a:\\lshields\\c64\\Diablo64\\src\\main.c"
# 1 "<built-in>" 1
# 1 "<built-in>" 3
# 345 "<built-in>" 3
# 1 "<command line>" 1
# 1 "<built-in>" 2
# 1 "a:\\lshields\\c64\\Diablo64\\src\\main.c" 2




const char* const hello_text = "Hello, World!";
char* const screen = (char*) (0x400);
unsigned char* color = (unsigned char*) (0xd800);
# 25 "a:\\lshields\\c64\\Diablo64\\src\\main.c"
static const unsigned char screen_offset_table_lowbyte[25] = {
    0x00, 0x28, 0x50, 0x78, 0xa0, 0xc8, 0xf0, 0x18, 0x40, 0x68,
    0x90, 0xb8, 0xe0, 0x08, 0x30, 0x58, 0x80, 0xa8, 0xd0, 0xf8,
    0x20, 0x48, 0x70, 0x98, 0xc0
};
static const unsigned char screen_offset_table_highbyte[25] = {
# 40 "a:\\lshields\\c64\\Diablo64\\src\\main.c"
    0x04, 0x04, 0x04, 0x04, 0x04, 0x04, 0x04, 0x05, 0x05, 0x05,
    0x05, 0x05, 0x05, 0x06, 0x06, 0x06, 0x06, 0x06, 0x06, 0x06,
    0x07, 0x07, 0x07, 0x07, 0x07
};



char * CalcScreenOffset(char x, char y)
{
    return (char *)((screen_offset_table_highbyte[(int)y] << 8) + screen_offset_table_lowbyte[(int)y] + x);
}

int main()
{
    unsigned int i = 0;
    unsigned int j=1;
    char c;





    *((unsigned char*) 0xd018) = 21;


    for (;;)
    {
        c = (char) (hello_text[i]);




        if (c >= 0x61 && c <= 0x7a)
        {
            c -= 0x20;
        }


        if (c == '\0') break;
        c -= 0x00;



        screen[i] = c;
        color[i] = (unsigned char) 1;


        if (j == i) {
            screen[i] = 0x01;
            color[i] = (unsigned char) 0x22;
        }


        i++;

    }



    *((unsigned char*) 0xd018) = 23;
# 122 "a:\\lshields\\c64\\Diablo64\\src\\main.c"
    return 0;
}
