#include <windows.h>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <chrono>
#include <conio.h>

int main()
{
    // 1. Open the port
    const wchar_t* port = L"\\\\.\\COM3";
    HANDLE h = CreateFileW(port, GENERIC_READ, 0, nullptr, OPEN_EXISTING, 0, nullptr);
    if (h == INVALID_HANDLE_VALUE)
    {
        wprintf(L"Could not open %ls (error %lu)\n", port, GetLastError());
        system("pause");
        return 1;
    }   

    // 2. Configure the port
    DCB dcb = {};
    dcb.DCBlength = sizeof(dcb);
    GetCommState(h, &dcb);
    dcb.BaudRate = CBR_57600; 
    dcb.ByteSize = 8;
    dcb.Parity = NOPARITY;
    dcb.StopBits = ONESTOPBIT;
    SetCommState(h, &dcb);

    COMMTIMEOUTS to = {};
    to.ReadIntervalTimeout        = MAXDWORD;
    to.ReadTotalTimeoutMultiplier = MAXDWORD;
    to.ReadTotalTimeoutConstant   = 50;
    SetCommTimeouts(h, &to);

    // 3. Log Settings
    const uint8_t HDR_FIRST = 0xA1;                    // header of column 0
    const int NCOL = 4;
    const int NHDR = 6;
    const double T_SAMPLE = 112e-6;
    const char*  names[NCOL] = { "bank_V1", "bank_V2", "bank_V3", "speed_mm_s" };
    const double scale[NCOL] = { 0.1, 0.1, 0.1, 1.0 };


    FILE* f = fopen("log.csv", "w");
    if (!f) { printf("Could not create log.csv\n"); return 1; }

    fprintf(f, "time_s");
    for (int c = 0; c < NCOL; c++) fprintf(f, ",%s", names[c]);
    fprintf(f, "\n");

    FILE* fb = fopen("burst.csv", "w");
    if (!fb) { printf("Could not create burst.csv\n"); return 1; }

    fprintf(fb, "burst,t_mark_s,time_s,bank_raw,bank_V\n");
    double tMark = 0; int k = 0, burstNo = 0;

    auto t0 = std::chrono::steady_clock::now();

    // 4 + 5. Read and decode
    enum State { WAIT_HEADER, WAIT_HI, WAIT_LO, WAIT_CHK };
    State state = WAIT_HEADER;
    int col = 0;
    uint8_t hi = 0;
    uint8_t lo = 0;

    uint8_t buf[64];
    DWORD n;
    int rows = 0;

    printf("Logging to log.csv. Press any key to stop.\n");

    while (!_kbhit())
    {
        if (!ReadFile(h, buf, sizeof(buf), &n, nullptr))
            break;                              // port error / unplugged

        for (DWORD i = 0; i < n; i++)
        {
            uint8_t b = buf[i];
            // printf("%02x ", b);
            bool isHeader = (b >= HDR_FIRST && b < HDR_FIRST + NHDR);

            switch (state)
            {
            case WAIT_HEADER:
                if (isHeader)
                {
                    col = b - HDR_FIRST;
                    state = WAIT_HI;
                }
                break;

            case WAIT_HI:
                if (isHeader )                  // can't be a real high byte, so it is a new header
                {
                    col = b - HDR_FIRST;        // Resync header 
                    break;                      // stay in WAIT_HI
                }
                hi = b;
                state = WAIT_LO;
                break;

            case WAIT_LO:
                lo = b;
                state = WAIT_CHK;
                break;

            case WAIT_CHK:
                if (b == (uint8_t)((HDR_FIRST + col) ^ hi ^ lo))
                {
                    double t = std::chrono::duration<double>(
                                std::chrono::steady_clock::now() - t0).count();
                    uint16_t raw = (uint16_t)((hi << 8) | lo);

                    if (col == 3)                                   // 0xA4 = speed frame
                        printf("\n>>> SPEED: %u mm/s (%.2f m/s)\n", raw, raw / 1000.0);
                    
                    if (col < NCOL)                                       // bank / shunt / speed -> log.csv
                    {
                        fprintf(f, "%.3f", t);
                        for (int c = 0; c < NCOL; c++)
                        {
                            if (c == col) fprintf(f, ",%g", raw * scale[c]);
                            else          fprintf(f, ",");
                        }
                        fprintf(f, "\n");
                        if (++rows % 20 == 0) fflush(f);    // save to disk regularly
                    }
                    else if (col == 4)                                    // 0xA5 marker: burst starts
                    {
                        tMark = t; k = 0; burstNo++;
                    }
                    else if (col == 5)                                    // 0xA6 burst sample -> burst.csv
                    {
                        unsigned pin = raw >> 12;
                        unsigned adc = raw & 0x3FF;
                        fprintf(fb, "%d,%.3f,%.6f,%u,%.2f\n",
                                burstNo, tMark, k++ * T_SAMPLE, adc, adc * 0.1325);
                        fflush(fb);
                    }
                }

                state = WAIT_HEADER;
                break;
            }
        }
    }

    fclose(f);
    fclose(fb);
    CloseHandle(h);
    printf("Done, %d rows written to log.\n", rows);
    return 0;
}