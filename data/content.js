/* ==========================================================================
   EDIT THIS FILE to change what the site says. Nothing else needs touching
   to add a project, a photo, a video or a code file. See README.md.

   Fields left empty ("" or []) are simply hidden on the page.
   ========================================================================== */

window.SITE = {
  name: "Sabah Al-Haidari",
  headline: ["Sabah", "Al-Haidari"],          // the two lines of the big title
  intro:
    "I build radio systems from the RF front end to the processor that interprets them: software-defined radio, FPGA signal processing and edge AI.",

  school: {
    name: "Michigan State University",
    detail: "B.S. Electrical Engineering and Computer Engineering, expected December 2027",
  },

  links: {
    email: "sabah.alhaidari10@gmail.com",
    github: "https://github.com/Subah21",      // check this matches your username
    linkedin: "",                              // paste your full LinkedIn URL
    resume: "",                                // e.g. "assets/resume.pdf" after you upload it
  },

  skills: [
    { group: "Languages", items: "Python, C and C++, Verilog, SQL, MATLAB" },
    { group: "RF and SDR", items: "HackRF One, GNU Radio, 5G NR, LoRaWAN, spectrum analysis, Keysight ADS, Ansys HFSS" },
    { group: "FPGA and embedded", items: "Nexys A7 (Artix-7), Vivado, Raspberry Pi 5, Hailo accelerator, Pixhawk and ArduPilot, ESP32-S3, nRF, Arduino" },
    { group: "Design and tools", items: "Altium Designer, LTSpice, Git, Linux" },
  ],
};

/* --------------------------------------------------------------------------
   PROJECTS. Order here is the order of the tabs.

   Each project can have:
     id        short lowercase name, used in the URL (#drone)
     tab       name on the tab           tabNote   small line under it
     title     heading inside the page   status    e.g. "In progress" (optional)
     role, org, period                   shown in the left column
     summary   one or two sentences      note      small muted line (optional)
     built     list of things you built (one sentence each)
     stack     list of tools / parts
     parts     [{ qty: 3, name: "ESP32-S3" }]   a hardware list (optional)
     links     [{ label: "GitHub repository", href: "https://..." }]
     figure    a diagram: see the examples below, or { kind:"image", src, alt, caption }
     media     photos and videos: shows a Gallery tab when not empty
     code      code files: shows a Code tab when not empty

   media examples (put the files in media/<id>/ and list them here):
     { type: "image",   src: "media/rig.jpg", alt: "The drone on the bench", caption: "Airframe with the Pi 5 and Hailo board" },
     { type: "video",   src: "media/flight.mp4", poster: "media/flight.jpg", caption: "First autonomous flight" },
     { type: "youtube", id: "dQw4w9WgXcQ", title: "Demo", caption: "Full walkthrough" },

   code examples (put the files in media/<id>/code/ or paste text directly):
     { file: "fir_bandpass.v", lang: "verilog", src: "media/fir_bandpass.v",
       note: "FIR band-pass filter", href: "https://github.com/Subah21/repo/blob/main/fir_bandpass.v" },
     { file: "snippet.py", lang: "python", text: "print('hello')" },
   lang can be: verilog, python, c, cpp, js, matlab, bash, text
   -------------------------------------------------------------------------- */

window.PROJECTS = [
  {
    id: "drone",
    tab: "Signal Intelligence Drone",
    tabNote: "FPGA, SDR and edge AI",
    title: "Autonomous Signal Intelligence Drone",
    role: "Individual project",
    period: "May 2025 to present",
    status: "In progress",
    summary:
      "An autonomous drone with onboard object detection and an encrypted telemetry link, paired with a ground station where an FPGA and a software-defined radio analyze the RF spectrum. The FPGA signal chain is built and verified on hardware; the airframe is in progress.",
    built: [
      "Built a ground-station signal chain in Verilog on a Nexys A7-100T (Artix-7): two DDS tone generators, a 63-tap FIR band-pass filter, and a UART link streaming results to a live Python display.",
      "Designed the FIR as a serial multiply-accumulate in Q1.15 fixed point, so one DSP slice does all 63 multiplies per sample instead of 63 parallel multipliers.",
      "Verified it bit-exact against a Python model in simulation (all 1000 outputs match), then measured about 83 dB rejection of an out-of-band 400 kHz tone on the board, matching simulation.",
      "In progress: onboard YOLOv8 detection on a Hailo accelerator with a Raspberry Pi, Pixhawk flight control over MAVLink, an AES-256 encrypted LoRa telemetry link, and HackRF One / GNU Radio capture on the ground.",
    ],
    stack: ["Verilog", "Vivado", "Nexys A7 (Artix-7)", "Python", "NumPy / SciPy", "GNU Radio", "ArduPilot"],
    links: [],
    figure: {
      kind: "flow",
      caption: "FPGA signal chain running on the Nexys A7 today.",
      stages: [
        {
          label: "Inside the FPGA",
          lanes: [
            {
              items: [
                { t: "DDS tone generators", s: "150 kHz (SW0) + 400 kHz (SW1)" },
                { link: "1 MHz samples" },
                { t: "63-tap FIR band-pass", s: "serial MAC, 1 DSP slice" },
                { link: "" },
                { t: "Capture buffer", s: "1024 input/output pairs" },
              ],
            },
          ],
        },
        { bridge: "UART\n115200 baud" },
        {
          label: "PC",
          lanes: [{ items: [{ t: "live_plot.py", s: "time + frequency plots" }] }],
        },
      ],
    },
    media: [
      { type: "image", src: "media/fpga-live-plot.png", alt: "Live plot of FPGA filter input and output", caption: "Running on the Nexys A7: 150 kHz passes, the 400 kHz tone drops from about -9 dB to -92 dB" },
      { type: "image", src: "media/fir-simulation.png", alt: "FIR filter simulation results", caption: "Vivado simulation compared with the Python model, before going on the board" },
    ],
    code: [
      { file: "fir_serial.v",     lang: "verilog", src: "media/fir_serial.v",     note: "63-tap FIR, one multiplier" },
      { file: "fpga_top.v",       lang: "verilog", src: "media/fpga_top.v",       note: "Top level: tones, filter, capture, UART" },
      { file: "dds.v",            lang: "verilog", src: "media/dds.v",            note: "DDS tone generator" },
      { file: "uart_tx.v",        lang: "verilog", src: "media/uart_tx.v",        note: "UART transmitter" },
      { file: "tb_fir.v",         lang: "verilog", src: "media/tb_fir.v",         note: "Self-checking testbench" },
      { file: "nexys_a7.xdc",     lang: "text",    src: "media/nexys_a7.xdc",     note: "Pin constraints" },
      { file: "make_fir_files.py",lang: "python",  src: "media/make_fir_files.py",note: "Coefficients and golden model" },
      { file: "make_sine_lut.py", lang: "python",  src: "media/make_sine_lut.py", note: "Sine table for the DDS" },
      { file: "live_plot.py",     lang: "python",  src: "media/live_plot.py",     note: "Reads the board, plots live" },
      { file: "plot_results.py",  lang: "python",  src: "media/plot_results.py",  note: "Plots simulation output" },
    ],
  },

  {
    id: "ofdm",
    tab: "Secure OFDM Research",
    tabNote: "5G NR and 6G physical layer",
    title: "Securely Precoded OFDM for 5G NR and 6G",
    role: "DoD-sponsored research internship",
    org: "Michigan State University, under Prof. Tongtong Li",
    period: "May 2026 to Dec 2026",
    summary:
      "Physical-layer research on secure waveforms for 5G NR and 6G, implemented and evaluated on software-defined radio hardware.",
    note: "More detail is available on request.",
    built: [
      "Implementing OFDM physical-layer waveforms for 5G NR and 6G on software-defined radios using securely precoded OFDM.",
      "Evaluating spectral efficiency against eavesdropping resistance.",
      "Characterizing channel estimation, pilot design and synchronization across simulated multipath environments.",
    ],
    stack: ["OFDM", "5G NR and 6G physical layer", "Software-defined radio"],
    links: [],
    figure: {
      kind: "ofdm",
      caption:
        "Background: OFDM subcarriers overlap in frequency yet stay orthogonal. At each subcarrier's center, every other subcarrier crosses zero.",
    },
    media: [],
    code: [],
  },

  {
    id: "solar",
    tab: "Solar Car Telemetry",
    tabNote: "Radio link and ground station",
    title: "Solar Car Telemetry and RF",
    role: "Telemetry sub-lead, RF and BMS engineer",
    org: "MSU Solar Car Club",
    period: "Jan 2025 to present",
    summary:
      "The radio link and ground station that let the chase vehicle watch Michigan State's solar car live: a Raspberry Pi relay and RFD900X radio on the car, and a Python ground station that decodes, checks, displays and logs every packet.",
    built: [
      "Wrote the ground station (server.py): reads the RFD900X modem over serial at 57,600 baud, finds 30-byte frames by their 0xA55A header, verifies a checksum, and uses sequence numbers to count lost packets and live link quality.",
      "Built the live dashboard (Flask + server-sent events): speed, battery voltage and current, power, motor RPM, temperature, fault codes, threshold alerts and session peaks, with a CSV log of every packet.",
      "Ran a 69-minute bench test through the radio link: 19,276 packets at about 5 per second, 99.4% delivered, with a single 285-second dropout.",
      "Traced a 4,072 mph reading in the logs to the speed field sending 0xFFFF (\"not available\") while stopped: 65,535 x 0.1 km/h = 4,072 mph.",
      "Developed CEPS firmware in C++ for the battery management system's microcontrollers.",
      "In progress: the team's own 915 MHz transmitter and receiver board, designed in Altium Designer, Keysight ADS and Ansys HFSS.",
    ],
    stack: ["Python", "Flask", "pySerial", "RFD900X", "Raspberry Pi Zero 2W", "C++", "Altium Designer", "Keysight ADS", "Ansys HFSS"],
    links: [],
    figure: {
      kind: "flow",
      caption: "Data path from the car to the chase vehicle. The dashed line is the radio link.",
      stages: [
        {
          label: "On the car",
          lanes: [
            {
              items: [
                { t: "Vehicle control unit", s: "speed, battery, motor, faults" },
                { link: "" },
                { t: "Raspberry Pi Zero 2W", s: "relay: packs 30-byte frames" },
                { link: "serial" },
                { t: "RFD900X radio", s: "air side" },
              ],
            },
          ],
        },
        { bridge: "RFD900X\nradio link" },
        {
          label: "Chase vehicle",
          lanes: [
            {
              items: [
                { t: "RFD900X radio", s: "USB, 57,600 baud" },
                { link: "" },
                { t: "server.py", s: "decode, checksum, loss count, CSV log" },
                { link: "server-sent events" },
                { t: "Browser dashboard", s: "live values and alerts" },
              ],
            },
          ],
        },
      ],
    },
    media: [
      { type: "image", src: "media/solar-telemetry-log.png", alt: "Speed, battery and packet timing over a 69-minute bench test", caption: "From the ground-station log: 19,276 packets over 69 minutes, 99.4% delivered" },
      { type: "image", src: "media/solar-radio-bench.jpg", alt: "Raspberry Pi Zero and RFD900X radio on the bench next to the dashboard", caption: "Bench setup: Pi Zero 2W relay and RFD900X radio, with the dashboard receiving" },
      { type: "image", src: "media/solar-dashboard.jpg", alt: "Ground-station dashboard", caption: "Live dashboard. The 4,072 mph peak is the 0xFFFF 'not available' value" },
      { type: "image", src: "media/solar-driver-display.jpg", alt: "Driver display on the bench", caption: "Driver display reading the same bench session" },
    ],
    code: [
      { file: "server.py", lang: "python", src: "media/solar-server.py", note: "Ground station: serial, decoding, SSE, CSV log" },
      { file: "dashboard.html", lang: "js", src: "media/solar-dashboard.html", note: "Live dashboard page" },
    ],
  },


  {
    id: "mapping",
    tab: "Spatial Mapping",
    tabNote: "LiDAR and wireless nodes",
    title: "Distributed Spatial Mapping",
    role: "Individual project",
    status: "In progress",
    summary:
      "A spatial-mapping system built from a Raspberry Pi 5 with a D500 LiDAR, three ESP32-S3 boards, three nRF boards and an Arduino Uno Q.",
    note: "Work in progress. Photos, wiring and code are added here as each stage works.",
    built: [],
    stack: ["Raspberry Pi 5", "D500 LiDAR", "ESP32-S3", "nRF", "Arduino Uno Q"],
    parts: [
      { qty: 1, name: "Raspberry Pi 5" },
      { qty: 1, name: "D500 LiDAR" },
      { qty: 3, name: "ESP32-S3" },
      { qty: 3, name: "nRF boards" },          // put the exact part number here
      { qty: 1, name: "Arduino Uno Q" },
    ],
    links: [],
    media: [],
    code: [],
  },

    {
    id: "dfts-ofdm",
    tab: "DFT-s-OFDM Audio Link",
    tabNote: "Coded OFDM in MATLAB",
    title: "Interleaved DFT-s-OFDM for Digital Audio",
    role: "Course project",
    org: "ECE 869 Wireless Communications, Michigan State University",
    period: "Fall 2026",
    summary:
      "An end-to-end coded digital audio link in MATLAB, comparing conventional OFDM with interleaved DFT-spread OFDM over an ideal channel and a frequency-selective two-ray channel.",
    built: [
      "Transmitter: 16-bit audio to bits, rate-3/4 IEEE 802.11 LDPC coding (486 to 648 bits), Gray-coded 16-QAM, 1024-point IFFT, cyclic prefix and root-raised-cosine pulse shaping.",
      "Interleaved DFT-s-OFDM (IFDMA): an energy-normalized DFT before mapping onto 512 uniformly spaced subcarriers.",
      "Receiver: matched filtering, frequency-domain equalization, soft LLR demapping and LDPC decoding back to playable audio.",
      "Cut mean PAPR of complete blocks from 15.02 dB to 2.20 dB, and the maximum from 30.10 dB to 5.31 dB.",
      "In the two-ray channel, DFT-s-OFDM reached BER below 1e-4 at 10.5 dB Eb/N0, versus 15 dB for conventional OFDM.",
    ],
    stack: ["MATLAB", "OFDM", "DFT-s-OFDM / IFDMA", "LDPC", "16-QAM", "Frequency-domain equalization"],
    links: [
      { label: "Full report (PDF)", href: "media/dfts-ofdm-report.pdf" },
    ],
    media: [
      { type: "image", src: "media/ber-dfts-ofdm.png", alt: "BER of interleaved DFT-s-OFDM", caption: "Decoded BER, interleaved DFT-s-OFDM: ideal vs two-ray channel" },
      { type: "image", src: "media/ber-ofdm.png", alt: "BER of conventional OFDM", caption: "Decoded BER, conventional OFDM: ideal vs two-ray channel" },
      { type: "image", src: "media/mse-dfts-ofdm.png", alt: "MSE of DFT-s-OFDM", caption: "Symbol-level MSE, DFT-s-OFDM" },
      { type: "image", src: "media/mse-ofdm.png", alt: "MSE of OFDM", caption: "Symbol-level MSE, OFDM" },
      { type: "image", src: "media/rrc-filter.png", alt: "Root-raised-cosine filter taps", caption: "61-tap root-raised-cosine pulse-shaping filter" },
      { type: "image", src: "media/two-ray-channel-response.png", alt: "Two-ray channel response", caption: "Sampled effective impulse response of the two-ray channel" },
      { type: "image", src: "media/ideal-channel-response.png", alt: "Ideal channel response", caption: "Sampled effective impulse response of the ideal channel" },
      { type: "audio", src: "media/song.mp3", caption: "Input audio sent through the link (5.7 s clip)" },
    ],
    code: [
      { file: "DFT_SP_OFDM.m", lang: "matlab", src: "media/DFT_SP_OFDM.m", note: "Full TX/channel/RX chain, BER and MSE sweep" },
    ],
  },

  {
    id: "antenna",
    tab: "Two-Strip Monopole Antenna",
    tabNote: "HFSS, fabrication, VNA",
    title: "Broadband Low-Profile Two-Strip Monopole Antenna",
    role: "Course project",
    org: "ECE 405 Antenna Theory and Design, Michigan State University",
    period: "Fall 2026",
    summary:
      "Designed, simulated, fabricated and measured a printed two-strip monopole (folded T-strip plus S-strip) based on an IEEE ISAPE design, adapted to a different substrate and a 7000 mm² board limit.",
    built: [
      "Modeled the antenna in Ansys HFSS on Rogers RO4350 (εr about 3.66, 1.524 mm), and tuned the T-strip crossbars and overlapping two-strip line to control matching.",
      "Fabricated the antenna and measured S11 on a vector network analyzer: minimum -27.87 dB at 3.235 GHz.",
      "Measured VSWR < 2 bandwidth of 545 MHz (2.82 to 3.37 GHz), a 17.6% fractional bandwidth centred at 3.09 GHz.",
      "Measured vertical and horizontal radiation patterns at 3 GHz in an anechoic chamber.",
    ],
    stack: ["Ansys HFSS", "Vector network analyzer", "Anechoic chamber", "Rogers RO4350", "Python"],
    links: [
      { label: "Full report (PDF)", href: "media/two-strip-monopole-report.pdf" },
    ],
    media: [
      { type: "image", src: "media/measured-s11.png", alt: "Measured S11 of the antenna", caption: "Measured S11: VSWR < 2 from 2.82 to 3.37 GHz" },
      { type: "image", src: "media/antenna-front.jpg", alt: "Front of the fabricated antenna", caption: "Fabricated antenna, front: folded T-strip and microstrip feed" },
      { type: "image", src: "media/antenna-back.jpg", alt: "Back of the fabricated antenna", caption: "Back: S-strip and ground plane" },
      { type: "image", src: "media/pattern-vertical-3ghz.png", alt: "Vertical radiation pattern at 3 GHz", caption: "Measured vertical pattern at 3 GHz" },
      { type: "image", src: "media/pattern-horizontal-3ghz.png", alt: "Horizontal radiation pattern at 3 GHz", caption: "Measured horizontal pattern at 3 GHz" },
      { type: "image", src: "media/hfss-s11-preliminary.png", alt: "Preliminary HFSS S11", caption: "Preliminary HFSS S11, before later geometry changes" },
    ],
    code: [],
  },
];
