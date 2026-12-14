# FPGA Edge Detector

## Executive Summary

All six stages of the Canny Edge Detector: RGB to grayscale, Gaussian Smoothing, Sobel Filtering, Non-Maximum Suppression, Double Thresholding, and Hystersis were implemented in Verilog and comapred against the Julia reference model `canny_model.jl`. Each stage was tested on five images: `1_cat`, `2_kl`, `3_scenery`, `4_palace`, and `5_swing`. All 30 stage outputs matched the reference with identical SHA-256 hashes, which confirms 100% bit accuracy.

## Purpose

The project is FPGA implementation of the Canny Edge Detector. The Julia script `canny_model.jl` serves as the reference. It writes the output of every stage as `.hex` files. The Verilog testbenches replay the same input and the hashes of the output are compared. A stage passes only if the hashes are identical.

## Pipeline

| Stage                         | RTL module              | Testbench                  | Input                 | Output                               | Latency (clocks)                   |
| ----------------------------- | ----------------------- | -------------------------- | --------------------- | ------------------------------------ | ---------------------------------- |
| RGB to grayscale              | `rgb_to_gray.v`         | `tb_rgb_to_gray.v`         | `input_rgb.hex`       | `output_gray.hex`                    | 1                                  |
| Gaussian smoothing            | `gaussian.v`            | `tb_gaussian.v`            | `output_gray.hex`     | `output_gaussian.hex`                | W + 2                              |
| Sobel magnitude and direction | `sobel.v`               | `tb_sobel.v`               | `output_gaussian.hex` | `output_sobel.hex`, `output_dir.hex` | W + 2                              |
| NMS                           | `nms.v`                 | `tb_sobel_nms.v`           | `output_gaussian.hex` | `output_nms.hex`                     | W + 3 (2W + 5 after Sobel)         |
| Threshold and hysteresis      | `threshold_hystersis.v` | `tb_sobel_nms_threshold.v` | `output_gaussian.hex` | `output_final.hex`                   | W + 3 (3W + 8 after Sobel and NMS) |


W is the image width. Each stage reads one pixel per clock and uses line buffers for the previous rows. `sobel_nms.v` chains Sobel and NMS. `sobel_nms_threshold.v` chains Sobel, NMS and threshold/hysteresis.


## Formula


**Grayscale:** `gray = (77R + 150G + 29B) >> 8`

**Gaussian smoothing (sigma = 0.85):** kernel `[1 2 1; 2 4 2; 1 2 1] / 16`, applied as a horizontal `[1 2 1]` pass and a vertical `[1 2 1]` pass. A 1-pixel border is left at 0.

**Sobel:** applied to the smoothed image as two 1D passes.
- `gx`: `(-1, 0, 1)` horizontally, then `(1, 2, 1)` vertically
- `gy`: `(1, 2, 1)` horizontally, then `(-1, 0, 1)` vertically
- `magnitude = min(|gx| + |gy|, 255)`

**Direction (quantised without division):** with `s = |gy| << 7`
- `s <= 53 * |gx|`: 0 (compare left and right)
- `s >= 309 * |gx|`: 2 (compare top and bottom)
- otherwise 1 if `gx` and `gy` have the same sign, else 3 (diagonals)

The constants 53/128 and 309/128 approximate tan(22.5 degrees) and tan(67.5 degrees).

**NMS:** a pixel keeps its magnitude only if it is greater than or equal to both neighbours along its gradient direction. Otherwise it is set to 0. A 2-pixel border is left at 0.

**Double threshold:** `T_HIGH = 100`, `T_LOW = 40`. A value at or above `T_HIGH` is strong. A value at or above `T_LOW` is weak. Anything else is discarded.

**Hysteresis:** a strong pixel is kept (255). A weak pixel is kept (255) only if at least one of its 8 neighbours is strong. All other pixels are 0. A 3-pixel border is left at 0.


## NMS Alignment Bug

The NMS output did not match the reference even though Sobel was 100% accurate and the NMS maths was correct. Time went into the testbench latency first, but 2W + 5 was right.

The bug was in the border mask. NMS counted rows and columns from reset, but the first real pixel only reaches the centre of the 3x3 window W + 3 clocks later. So the counters were pointing at the wrong pixel. Row 1 and column 1 got through when they should be zero, and columns W-4 and W-3 were zeroed when they should be kept.

The mistake was assuming "counter starts at reset" meant "counter knows which pixel is being processed". It only does if the data starts at reset too. Only the borders were wrong, which pointed at the mask from the start.

The fix is a `waittimer` counter that waits until the first pixel reaches the centre of the window. `cx` and `cy` only start counting after that. `AFTER_SOBEL` picks the wait: W + 2 standalone, 2W + 5 behind Sobel. The threshold/hysteresis stage does the same (`AFTER_SOBEL_NMS`, 3W + 8).

Note:
- Line up every position counter with the data, not with reset.
- A valid signal passed along with the data would remove the hard-coded latencies.

## Results

A stage passes when the RTL output hash equals the reference hash. The same hash is listed for both.


### 1_cat.jpg

| Stage                           | Reference File  | Reference SHA-256   | RTL Output SHA-256                                               | Match |
| ------------------------------- | --------------- | ------------------- | ---------------------------------------------------------------- | ----- |
| RGB to Grayscale                | 1_gray.hex      | output_gray.hex     | 7339fa048cf27d0241f9180e9e7e0ba5b65d56981be46c1d1f4a410e10547669 | Yes   |
| Grayscale to Gaussian Smoothing | 2_blurred.hex   | output_gaussian.hex | 86bf70fa3cf5ada480409f1ca6ca9c664d70f5f1433565124a60b94f6f95035b | Yes   |
| Gaussian Smoothing to Sobel     | 3_edges.hex     | output_sobel.hex    | 40fc62221a79be3a63333a04fce196f62ee92dadf12ff7062d5401f9734655dd | Yes   |
| Sobel Direction                 | 4_direction.hex | output_dir.hex      | a7c1a4a0f6d7110ddc5f826e342d11fda62b744d2278ae190b1a9d2cf9e12345 | Yes   |
| NMS                             | 5_nms.hex       | output_nms.hex      | 268f32e2c08049469431179d85fb3a8ab1c60c9f26a3be75daae108f61f98152 | Yes   |
| Thresholding & Hystersis        | 6_final.hex     | output_final.hex    | f6227b284a80eb175364c0d86f45131bdd6f5be68f6f0e987d87a3766830ffc4 | Yes   |

### 2_kl.jpg

| Stage                           | Reference File  | Reference SHA-256   | RTL Output SHA-256                                               | Match |
| ------------------------------- | --------------- | ------------------- | ---------------------------------------------------------------- | ----- |
| RGB to Grayscale                | 1_gray.hex      | output_gray.hex     | 88413db114e73f07f08ddc4bc648d3ecda909ef47b8c09411c7e8cf510fcb6c0 | Yes   |
| Grayscale to Gaussian Smoothing | 2_blurred.hex   | output_gaussian.hex | 21d98df6460e4de6cd60741679e1af55101c05341db17a616307c9d541d42538 | Yes   |
| Gaussian Smoothing to Sobel     | 3_edges.hex     | output_sobel.hex    | 7560d3e56c00961dcc0495875c5665a35e5a19f64bc4429edc46742a71fc3e3d | Yes   |
| Sobel Direction                 | 4_direction.hex | output_dir.hex      | b8e4ade20be8cf2c21982ec62ebe05b23746a6d72c17efc77ad12d3ee66662f6 | Yes   |
| NMS                             | 5_nms.hex       | output_nms.hex      | 44496949246d30a7bc5d219b17700321847fdb2d42b1edfa3f0d643e12484c65 | Yes   |
| Thresholding & Hystersis        | 6_final.hex     | output_final.hex    | 8f1c2eed0b86a2a7975525948273517a446b6ef681e0a5bd0c7470f288157b24 | Yes   |

### 3_scenery.jpg

| Stage                           | Reference File  | Reference SHA-256   | RTL Output SHA-256                                               | Match |
| ------------------------------- | --------------- | ------------------- | ---------------------------------------------------------------- | ----- |
| RGB to Grayscale                | 1_gray.hex      | output_gray.hex     | 1d046f93c6e638b01a8cbc03ad1353294a815f7568adb304c04d9ac307b4152e | Yes   |
| Grayscale to Gaussian Smoothing | 2_blurred.hex   | output_gaussian.hex | dbd6f924a841af31ac32165cab6f805623a3b3006c1f21b26fbba7b9058fa9fb | Yes   |
| Gaussian Smoothing to Sobel     | 3_edges.hex     | output_sobel.hex    | 0859021e37dcfbb2f261f76fcebc5feed42fa3ff1fd0ec8c8abd81a779e1566b | Yes   |
| Sobel Direction                 | 4_direction.hex | output_dir.hex      | 465452a56bb0cb12aa03a9a03d0a84110c73f134ea8dfeaeb8d3626558c61e7b | Yes   |
| NMS                             | 5_nms.hex       | output_nms.hex      | 76600adf0de0622add8b29d7d1469eaa09098bdf1974f8fc7bea4490c9c1bea9 | Yes   |
| Thresholding & Hystersis        | 6_final.hex     | output_final.hex    | 4d3eb45e95d3ec34f77843193f6b7806ef00f40ff128a240e615086a0c894178 | Yes   |

### 4_palace.jpg

| Stage                           | Reference File  | Reference SHA-256   | RTL Output SHA-256                                               | Match |
| ------------------------------- | --------------- | ------------------- | ---------------------------------------------------------------- | ----- |
| RGB to Grayscale                | 1_gray.hex      | output_gray.hex     | 0604d70b6aa8e63992ac367b959069eed0f2e2352786bbe89f5a6ca77d9f903f | Yes   |
| Grayscale to Gaussian Smoothing | 2_blurred.hex   | output_gaussian.hex | ab2422f1b62dfd6ca7f004b472b1815269686d73d67a97c9ea226c38332525c9 | Yes   |
| Gaussian Smoothing to Sobel     | 3_edges.hex     | output_sobel.hex    | 8cb8eee9d138ebd202ddd6ca2320df05e45e7841c5325ba47449f0a18959fdaf | Yes   |
| Sobel Direction                 | 4_direction.hex | output_dir.hex      | 6bb789f920a7f799b4b75ea97a9307eefe2f8f63053ca3fb8da83efe617f3fdf | Yes   |
| NMS                             | 5_nms.hex       | output_nms.hex      | 2272d4a9b40da61d0db9ef1b78a9fe429b9b38e4dae5b1e961a3002433f8c19b | Yes   |
| Thresholding & Hystersis        | 6_final.hex     | output_final.hex    | a62b0e71b5e4dc78d20ec3ea431c2d5a6c4fca8a6524e60467c99e28d3126dd8 | Yes   |

### 5_swing.jpg

| Stage                           | Reference File  | Reference SHA-256   | RTL Output SHA-256                                               | Match |
| ------------------------------- | --------------- | ------------------- | ---------------------------------------------------------------- | ----- |
| RGB to Grayscale                | 1_gray.hex      | output_gray.hex     | 611c7a0e1bfccaf1193361feb302355c0ddbf279cb5933325a8d59d68e95a90e | Yes   |
| Grayscale to Gaussian Smoothing | 2_blurred.hex   | output_gaussian.hex | a92894e6e6820d9e55221571f40756b726814c95046d954548407d28bd26a0f8 | Yes   |
| Gaussian Smoothing to Sobel     | 3_edges.hex     | output_sobel.hex    | 07877222e1e1b086992c1062e60196f427167ced6beaccaa8851620d49d8a5b3 | Yes   |
| Sobel Direction                 | 4_direction.hex | output_dir.hex      | 8b6f6c880cad38d8055b956b6eb3ebf3272c552890785c011dbcacb21c9f72f5 | Yes   |
| NMS                             | 5_nms.hex       | output_nms.hex      | 1a37f46ca79cc2494f03c288532312fe4cf5315f0e3feff065619f519c419fff | Yes   |
| Thresholding & Hystersis        | 6_final.hex     | output_final.hex    | 1cffd6aebef24eaef1da5408465ed591b7f3e7972aea9097e5ca8018c8a4d7a1 | Yes   |

## Limitations
1. The modules take no image height. The bottom border rows are zeroed by the testbench and not by the RTL
2. `MAX_WIDTH` of the image is 640 by default. `img_width` is 10 bits, widths above 1023 are not supported
3. Pixels must arrive on every clock with no gaps, starting on the first clock after reset, and one frame per reset