%% Interleaved DFT-spread OFDM (IFDMA)
clear;clc;close all;

M = 16;                 % 16-QAM
K = 4;                  % Bits per symbol
symOrder = [12 14 10 8 13 15 11 9 5 7 3 1 4 6 2 0];
Es = mean(abs(qammod(0:15, M, symOrder)).^2);        % Es = 10
code_rate = 3/4;                                     % LDPC code rate
Eb = Es/(K*code_rate);                               % Eb = 10/3
FFT_SIZE = 1024;
DFT_SIZE = 512;
Q = FFT_SIZE/DFT_SIZE;
Number_Of_CP = FFT_SIZE/4;                           % 256-cp because cp = FFT/4
EbN0_dB = 0:0.5:20;
EsN0_dB = EbN0_dB + 10*log10(K*code_rate);           % converting the bit-level SNR to symbol-level SNR

%% This is loading and converting the MP3 into a Nx1 binary vector
[audio, Fs] = audioread('song.mp3');                  % loading my mp3 file
audio_size = size(audio);                             % saving the dimensions for reconstruction
audio_scaled = round(audio * 2^15);                   % converting audio samples into 16-bit integers
audio_scale = max(-32768,min(32767,audio_scaled));    % it clamps every sample in audio_scale so it stays inside the 16-bit integer range
audio_integer = int16(audio_scale);                   % converts the numeric values of audio_scale into a signed 16-bit integer array
audio_unsigned = typecast(audio_integer(:),'uint16'); % turning audio into a Nx1 vector and 16-bit unsigned 16-bits. (getting rid of the negatives)
audio_binary = dec2bin(audio_unsigned,16);            % turning the audio into 16 bit value like ---> 0000-1000-01010-1111
audio_bits = reshape(audio_binary.'-'0', [], 1);      % reshapes the audio_bits by taking it's transpose and turning it into a Nx1 vector


%% This is all of the ldpc part on the TX
P = [16 17 22 24  9  3 14 -1  4  2  7 -1 26 -1  2 -1 21 -1  1  0 -1 -1 -1 -1
    25 12 12  3  3 26  6 21 -1 15 22 -1 15 -1  4 -1 -1 16 -1  0  0 -1 -1 -1
    25 18 26 16 22 23  9 -1  0 -1  4 -1  4 -1  8 23 11 -1 -1 -1  0  0 -1 -1
    9  7  0  1 17 -1 -1  7  3 -1  3 23 -1 16 -1 -1 21 -1  0 -1 -1  0  0 -1
    24  5 26  7  1 -1 -1 15 24 15 -1  8 -1 13 -1 13 -1 11 -1 -1 -1 -1  0  0
    2  2 19 14 24  1 15 19 -1 21 -1  2 -1 24 -1  3 -1  2  1 -1 -1 -1 -1  0];

Block_Size = 27;
H = ldpcQuasiCyclicMatrix(Block_Size, P); % It's a 162 x 648 parity check matrix
Config_Encoder = ldpcEncoderConfig(H);
Number_Of_Information = Config_Encoder.NumInformationBits; % 486 Info bits per frame
original_bit_count = length(audio_bits);
Number_Of_Frames = ceil(original_bit_count / Number_Of_Information);                % we use ceiling because it would round up number of frames so no bits are lost
padding_bits = Number_Of_Frames * Number_Of_Information - original_bit_count;       % we calculate how many padding zeros we would need to use later in the last frame
padded_bits = [audio_bits; zeros(padding_bits,1)];                                  % we added/appended those padded zero bits into our audio bits
Information_Frames = reshape(padded_bits, Number_Of_Information, Number_Of_Frames); % reshapes the matrix where Number_Of_Information = number of rows and Number_Of_Frames = number of columns
encodeBits = ldpcEncode(Information_Frames, Config_Encoder); 

%% This is the 16-QAM part on the TX
TX_SYM = qammod(encodeBits, M, symOrder, InputType="bit", UnitAveragePower=false);

%% This is the IFFT part on the TX + the DFT part for the new OFDM

TX_serial = TX_SYM(:); % we serialize all QAM symbols in LDPC frame order before forming DFT blocks

original_symbols = length(TX_serial);   % saving the number of QAM symbols before the DFT padding

padding_symbols = mod(-original_symbols, DFT_SIZE);   % number of zero-valued complex symbols needed to fill the last 512-row block

TX_padded = [TX_serial; zeros(padding_symbols,1)];    % we are adding the DFT-block padding which is different from the LDPC bit padding

TX_frames = reshape(TX_padded, DFT_SIZE, []);         % then we group the QAM symbols into columns of 512 symbols, one column per DFT block.

% the new part for the interleaved DFT-OFDM
TX_DFT = fft(TX_frames, DFT_SIZE, 1)/sqrt(DFT_SIZE);   % this is the DFT precoding

% the two code lines are implementing a Interleaved subcarrier mapping
TX_mapped = zeros(FFT_SIZE, size(TX_DFT,2));
TX_mapped(1:Q:end, :) = TX_DFT;

% the original signal where we implement IFFT
Y = ifft(TX_mapped, FFT_SIZE, 1);

%% calculating the PAPR. (the main reason for this new variation of OFDM)

PAPR = max(abs(Y).^2, [], 1) ./ mean(abs(Y).^2, 1);

PAPR_dB = 10*log10(PAPR);

% the two code lines below were AI generated to help me see and the know
% actual value of the PAPR of this system compared to a normal OFDM
fprintf('Average block PAPR = %.4f dB\n', mean(PAPR_dB));
fprintf('Maximum block PAPR = %.4f dB\n', max(PAPR_dB));

%% Adding the cyclic prefix

CP = Y(end-Number_Of_CP+1:end, :);  % takes the last 256 rows of the matrix
OFDM_frames = [CP; Y];              % prepend the cyclic prefix/ attach the 128 row copies to the top of Y matrix
txSignal = OFDM_frames(:);          % serialize OFDM symbols for transmission. (converts our matrix of OFDM symbols into 1 continuous of time-domain samples. vector())

%% digital to analog conversion and filter design right before transmission

beta = 0.5;             % roll-off factor that controls the BW of the filter
span = 6;               % filter extends across 6 IFFT sample intervals
sps = 10;               % samples per symbol --> 10
g = rcosdesign(beta, span, sps, 'sqrt');   % creating the filter

impz(g);

txSignal_Filtered = upfirdn(txSignal, g, sps);   % Upsamples the OFDM signal by 10 and then apply the RRC filter to it.

%% creating the channels and sending the signals through them

% ideal channel
b = 1;
channel_1 = filter(b, 1, txSignal_Filtered); % created the ideal channel and passing my filtered signal through it


% Two-ray channel: b(t) = delta(t) - 0.75*delta(t - 1.5*T_0). (why 15? because the waveform has 10 samples per T_0)
time_delay = [zeros(1,15), 0.75];     % creates a 1x15 vector with zeros for our delay
                                      % because we have a delay of (1.5 x T_0) where T_0 = time interval between
                                      % IFFT samples and it's samples and NOT seconds.
                                      % so it would be like this 0*x[n] +
                                      % 0*x[n-1] + ..... 0.75*x[n-15]
channel_2 = channel_1 - filter(time_delay, 1, txSignal_Filtered);

%% convolving the 3 filter coefficients

% ideal channel
h_1 = conv(conv(g, b), g);
h_1_sampled = h_1(1:sps:end);

% Impulse response of the two-ray channel. (it has both the dirac_delta(t) at zero and the -0.75 amplitude at 15)
b_2 = [1, zeros(1,14), -0.75];

% Multipath/2-ray channel
h_2 = conv(conv(g, b_2), g);
h_2_sampled = h_2(1:sps:end);

figure;
stem((0:length(h_1_sampled)-1)-span,h_1_sampled);
grid on;
xlabel('sample index k (units of T_0)');
ylabel('Amplitude');
title("Ideal channel combined impulse response");

figure;
stem((0:length(h_2_sampled)-1)-span,h_2_sampled);
grid on;
xlabel('sample index k (units of T_0)');
ylabel('Amplitude');
title("Multipath channel combined impulse response");

%% Adding AWGN to both channels

% we calculate the transmitted signal power hence why we called 
% for txSignal_Filtered instead of the signals going through the channels
p_tx = mean(abs(txSignal_Filtered).^2);
signalpower = 10*log10(p_tx);

% Initializing the BER & MSE so that we can store them for 
% all of our different SNR values
BER1 = zeros(size(EsN0_dB));
MSE1 = zeros(size(EsN0_dB));

BER2 = zeros(size(EsN0_dB));
MSE2 = zeros(size(EsN0_dB));


for i = 1:length(EsN0_dB)
    
    N0 = Es / 10^(EsN0_dB(i)/10); % amount of noise we introduce into our signal at each SNR value
    noise_variance = N0/FFT_SIZE;
    SNR(i) = 10*log10(p_tx/noise_variance);
    channel_1_noisy = awgn(channel_1,SNR(i),signalpower);
    channel_2_noisy = awgn(channel_2,SNR(i),signalpower);

    %% Matched filtering and receiver synchronization for channel 1 (this is the modified version with the DFT) 

    rxSignal1 = filter(g, 1, channel_1_noisy);                % apply the receiver matched RRC filter

    rxSignal1 = rxSignal1(length(g):end);               % remove the RRC filter delay

    rxSignal1 = rxSignal1(1:sps:end);                     % downsample to IFFT rate

    rxSignal1 = rxSignal1(1:length(txSignal));          % we copy exactly the transmitted CP-bearing stream length.

    rxFrames1 = reshape(rxSignal1, FFT_SIZE + Number_Of_CP, []);  % we restore the 1280, 1024+256, frame matrix

    rxNoCP1 = rxFrames1(Number_Of_CP+1:end, :);       % we discard the first 256 samples of each column. (get rid of cp)

    rxSymbols1 = fft(rxNoCP1, FFT_SIZE, 1);           % we apply 1024 point FFT to recover the subcarriers

    %Interleaved subcarrier demapping. 
    % (it extracts the subcarriers that we occupied at the transmitter)
    rxDemapped1 = rxSymbols1(1:Q:end, :);

    rxDataSymbols1 = rxSymbols1(:);

    % undoing the DFT precoding
    rxDataSymbols1 = ifft(rxDemapped1, DFT_SIZE, 1)*sqrt(DFT_SIZE);

    rxDataSymbols1 = rxDataSymbols1(1:original_symbols);    % we only remove the zeros that were added before the DFT precoding

    rxDataSymbols1 = reshape(rxDataSymbols1, size(TX_SYM));  % the restoration of the 162 LDPC frames of QAM matrix

    N0_FFT = noise_variance * FFT_SIZE;                   % noise variance after FFT

    rxData1 = qamdemod(rxDataSymbols1, M, symOrder, OutputType="approxllr", UnitAveragePower=false, NoiseVariance=N0_FFT);

    Config_Decoder = ldpcDecoderConfig(H);
    decodedFrames = ldpcDecode(rxData1, Config_Decoder, 15);
    decodedBits1 = decodedFrames(:);
    decodedBits1 = decodedBits1(1:original_bit_count);


    BER1(i) = mean(decodedBits1 ~= audio_bits);
    MSE1(i) = mean(abs(TX_SYM(:) - rxDataSymbols1(:)).^2);
    

    %% Matched filtering and receiver synchronization for channel 2 (this is the modified version with the DFT)

    rxSignal = filter(g, 1, channel_2_noisy);                % apply the receiver matched RRC filter

    rxSignal = rxSignal(1:sps:end);                     % downsample to IFFT rate

    rxSignal = rxSignal(1:length(txSignal));          % cut down the filter tail to the original CP length.

    rxFrames = reshape(rxSignal, FFT_SIZE + Number_Of_CP, []);   % we reassemble the received time stream into 1280 sample OFDM columns

    rxNoCP = rxFrames(Number_Of_CP+1:end, :);                %  remove the first 256 samples from each received OFDM column

    rxSymbols = fft(rxNoCP, FFT_SIZE, 1);           % performing the 1024 point FFT to recover the received subcarriers

    H_channel = fft(h_2_sampled(:), FFT_SIZE);      % FFT of the causal combined channel taps; includes gain and phase delay.

    %Interleaved subcarrier demapping. 
    % (it extracts the subcarriers that we occupied at the transmitter)
    rxDemapped = rxSymbols(1:Q:end, :);

    % the channel response of the occupied subcarriers
    H_occupied = H_channel(1:Q:end);

    % channel equalization for our new DFT implementation
    rxEqualized = rxDemapped ./ H_occupied;

    % undoing the DFT precoding
    rxDataSymbols = ifft(rxEqualized, DFT_SIZE, 1)*sqrt(DFT_SIZE);

    rxDataSymbols = rxDataSymbols(:);

    rxDataSymbols = rxDataSymbols(1:original_symbols);

    rxDataSymbols = reshape(rxDataSymbols, size(TX_SYM));

    % I deleted the channel gain because normally in a OFDM,
    % each QAM symbol occupies one subcarrier. But, in DFT-OFDM
    % each QAM symbol is spread across all the occupied subcarriers.
    % So after their inverse DFT, their noise contributions are combined
    N0_effective = N0_FFT * mean(1 ./ abs(H_occupied).^2);

    rxData = qamdemod(rxDataSymbols, M, symOrder, OutputType="approxllr", UnitAveragePower=false, NoiseVariance=N0_effective);

    %% LDPC decoding and audio reconstruction

    Config_Decoder = ldpcDecoderConfig(H);
    decodedFrames = ldpcDecode(rxData, Config_Decoder, 15);
    decodedBits = decodedFrames(:);
    decodedBits = decodedBits(1:original_bit_count);

    %% calculating BER & MSE

    BER2(i) = mean(decodedBits ~= audio_bits);
    MSE2(i) = mean(abs(TX_SYM(:) - rxDataSymbols(:)).^2);

    %% Reconstructing the audio file
    if ismember(EbN0_dB(i), [0 4 8 12 16 20])
        %% channel 1 - Ideal channel
        rx_binary1 = reshape(decodedBits1, 16, []).';

        rx_unsigned1 = uint16(bin2dec(char(rx_binary1 + '0')));

        rx_integer1 = typecast(rx_unsigned1(:), 'int16');

        rx_audio1 = reshape(double(rx_integer1) / 2^15, audio_size);

        % Save and play the reconstructed ideal-channel audio
        filename = sprintf('Channel_1_SNR_%.1f_dB.wav', EbN0_dB(i));
        audiowrite(filename, rx_audio1, Fs);

        %% channel 2 - Multipath channel
        % Group the bits into rows of 16 bits per audio sample
        rx_binary = reshape(decodedBits, 16, []).';
    
        % Convert binary bits into unsigned 16-bit integers
        rx_unsigned = uint16(bin2dec(char(rx_binary + '0')));
    
        % Convert unsigned integers back to signed 16-bit integers
        rx_integer = typecast(rx_unsigned(:), 'int16');
    
        % Reverse the original scaling
        rx_audio = double(rx_integer) / 2^15;
    
        % Restore the original audio dimensions
        rx_audio = reshape(rx_audio, audio_size);
    
        % Save and play the reconstructed audio
        filename = sprintf('Channel_2_SNR_%.1f_dB.wav', EbN0_dB(i));
    
        audiowrite(filename, rx_audio, Fs);

    end

end

%% BER for both channels

figure;
semilogy(EbN0_dB, BER1, '-o', 'LineWidth', 1.5);
hold on;
semilogy(EbN0_dB, BER2, '-s', 'LineWidth', 1.5);

grid on;
xlabel('E_b/N_0 (dB)');
ylabel('Bit Error Rate');
title('BER Performance of Interleaved DFT-OFDM');
legend('Ideal Channel', 'Multipath Channel');

%% MSE for both channels

figure;
plot(EbN0_dB, 10*log10(MSE1), '-o', 'LineWidth', 1.5);
hold on;
plot(EbN0_dB, 10*log10(MSE2), '-s', 'LineWidth', 1.5);

grid on;
xlabel('E_b/N_0 (dB)');
ylabel('MSE (dB)');
title('Symbol-Level MSE Performance of Interleaved DFT-OFDM');
legend('Ideal Channel', 'Multipath Channel');