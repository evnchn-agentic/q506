/*
 * fix_gpio_pad.c - Fix ELAN touchscreen GPIO pad on Fujitsu Q506
 *
 * Sets Cherry Trail Southeast GPIO pin 77 PMODE from 1 (native) to 0 (GPIO),
 * enabling the touchscreen interrupt. Requires iomem=relaxed kernel parameter.
 *
 * Build: cc -o fix_gpio_pad fix_gpio_pad.c
 * Usage: sudo ./fix_gpio_pad
 */
#include <stdio.h>
#include <stdlib.h>
#include <fcntl.h>
#include <sys/mman.h>
#include <unistd.h>
#include <stdint.h>

#define SE_BASE     0xFED98000UL
#define MAP_SIZE    0x8000
#define PAD_OFFSET  0x5810  /* Pin 77: family 5 base 0x5800 + index 2 * 8 */

int main(void)
{
    int fd = open("/dev/mem", O_RDWR | O_SYNC);
    if (fd < 0) {
        perror("open /dev/mem");
        return 1;
    }

    volatile uint32_t *map = mmap(NULL, MAP_SIZE, PROT_READ | PROT_WRITE,
                                  MAP_SHARED, fd, SE_BASE);
    if (map == MAP_FAILED) {
        perror("mmap");
        close(fd);
        return 1;
    }

    uint32_t padcfg0 = map[PAD_OFFSET / 4];
    uint32_t padcfg1 = map[PAD_OFFSET / 4 + 1];
    int pmode = (padcfg0 >> 9) & 7;

    printf("Before: padcfg0=0x%08x padcfg1=0x%08x PMODE=%d\n", padcfg0, padcfg1, pmode);

    if (pmode == 0) {
        printf("Already in GPIO mode, nothing to do.\n");
    } else {
        uint32_t new = padcfg0;
        new &= ~(7u << 9);   /* Clear PMODE to 0 (GPIO mode) */
        new |=  (1u << 7);   /* GPIOTXDIS=1 (input only) */
        new &= ~(1u << 8);   /* GPIORXDIS=0 (enable RX) */

        printf("Writing: padcfg0=0x%08x PMODE=%d\n", new, (new >> 9) & 7);
        map[PAD_OFFSET / 4] = new;

        uint32_t verify = map[PAD_OFFSET / 4];
        printf("Verify:  padcfg0=0x%08x PMODE=%d\n", verify, (verify >> 9) & 7);
    }

    munmap((void *)map, MAP_SIZE);
    close(fd);
    printf("Done!\n");
    return 0;
}
