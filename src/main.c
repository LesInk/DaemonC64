//
// Example
//

const char* const hello_text = "Hello, World!";
char* const screen = (char*) (0x400);
unsigned char* color = (unsigned char*) (0xd800);

// In this versio of calculating the screen offset, we will use a table
// of 25 elements, each element is the offset of the first character of the row
// The table is called screen_offset_table
// static const unsigned int screen_offset_table[25] = {
//     0x0000, 0x0028, 0x0050, 0x0078, 0x00a0, 0x00c8, 0x00f0, 0x0118, 0x0140, 0x0168,
//     0x0190, 0x01b8, 0x01e0, 0x0208, 0x0230, 0x0258, 0x0280, 0x02a8, 0x02d0, 0x02f8,
//     0x0320, 0x0348, 0x0370, 0x0398, 0x03c0
// };
// CalcScreenOffset now returns the offset of the character at x, y using the table
// unsigned int fastcall CalcScreenOffsetOld2(char x, char y)
// {
//     return screen_offset_table[y] + x;
// }

// In this version of calculating the screen offset, we will use two tables, one contains the high byte of the offset and
// the other contains the low byte of the offset. This allows a simple lookup of the offset by combining the high and low bytes.
static const unsigned char screen_offset_table_lowbyte[25] = {
    0x00, 0x28, 0x50, 0x78, 0xa0, 0xc8, 0xf0, 0x18, 0x40, 0x68,
    0x90, 0xb8, 0xe0, 0x08, 0x30, 0x58, 0x80, 0xa8, 0xd0, 0xf8,
    0x20, 0x48, 0x70, 0x98, 0xc0
};
static const unsigned char screen_offset_table_highbyte[25] = {
//  The following offsets allow us to easily get the high bytes (top 8 bits) of each offset
//    0x0000, 0x0028, 0x0050, 0x0078, 0x00a0, 0x00c8, 0x00f0, 0x0118, 0x0140, 0x0168,
//    0x0190, 0x01b8, 0x01e0, 0x0208, 0x0230, 0x0258, 0x0280, 0x02a8, 0x02d0, 0x02f8,
//    0x0320, 0x0348, 0x0370, 0x0398, 0x03c0
//  The high bytes are:
//    0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x01, 0x01, 0x01,
//    0x01, 0x01, 0x01, 0x02, 0x02, 0x02, 0x02, 0x02, 0x02, 0x02,
//    0x03, 0x03, 0x03, 0x03, 0x03
//  But we need the high bytes to be starting at 0x0400, so we add 0x04 to each high byte
    0x04, 0x04, 0x04, 0x04, 0x04, 0x04, 0x04, 0x05, 0x05, 0x05,
    0x05, 0x05, 0x05, 0x06, 0x06, 0x06, 0x06, 0x06, 0x06, 0x06,
    0x07, 0x07, 0x07, 0x07, 0x07
};

// Now, we can calculate the screen offset by looking up the high and low bytes in the tables, combinging
// them and adding x to the result
char * CalcScreenOffset(char x, char y)
{
    return (char *)((screen_offset_table_highbyte[(int)y] << 8) + screen_offset_table_lowbyte[(int)y] + x);
}

int main() 
{
    unsigned int i = 0;
    unsigned int j=1;
    char c;
    #if 0
    char xCoord;
    char yCoord;
    #endif

    *((unsigned char*) 0xd018) = 21;

    // In this loop, we copy the hello_text to the screen memory
    for (;;) 
    {
        c = (char) (hello_text[i]);
        // In PETASCII, the the second C64 ROM set, the lower case 'a' to 'z' are 0x01 to 0x1a. Upper case 'A' to 'Z' are 0x41 to 0x5a.
        // In ASCII, the lower case 'a' to 'z' are 0x61 to 0x7a. Upper case 'A' to 'Z' are 0x41 to 0x5a.
        // To convert ASCII to PETASCII, we must subtract 0x60 from the ASCII value if it is in the range of 0x61 to 0x7a.
        // Let's convert ASCII to PETASCII for character c:
        if (c >= 0x61 && c <= 0x7a) 
        {
            c -= 0x20;
        }
        
        // If the character is '\0', we break the loop
        if (c == '\0') break;
        c -= 0x00;

        // We write the character to the screen memory and set the color to white
        // The colors are listed in the C64 Programmer's Reference Guide
        screen[i] = c;
        color[i] = (unsigned char) 1;

        // However, if i is equal to j, we write a question mark instead
        if (j == i) {
            screen[i] = 0x01;
            color[i] = (unsigned char) 0x22;
        }

        // We increment the index to move to the next character
        i++;

    }

    // Now we shift the c64 character rom set from uppercase to lowercase
    // by setting the bit in the control register at 0xd018
    *((unsigned char*) 0xd018) = 23;

    // Hold here so the program does not fall back to BASIC with READY.
    for (;;) {
        // Idle forever; add input handling here when needed.
    }

#if 0
    for (xCoord=0; xCoord<40; xCoord++) 
    {
        for (yCoord=25; yCoord!=0; yCoord--) 
        {
            register char *p = CalcScreenOffset(xCoord, yCoord);
            // We calculate the screen offset
            //*p = 0x20 + (xCoord % 10);
            *p = xCoord;

            // To get the color, we xor the address with 0x400 and add 0xd800 or simply
            // add 0xd400 to the address. We can modify just the upper byte of the address
            *((char *)(((unsigned int)p)+0xD400)) = (unsigned char) 1;

            // We write the character to the screen memory and set the color to white
            //screen[offset] = 0x20 + (xCoord % 10);
            //color[offset] = (unsigned char) 1;
            p += 40;
        }
    }
#endif
    return 0;
}
