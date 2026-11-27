using ImageCore, ImageIO, FileIO


images = [
    "1_cat.jpg",
    "2_kl.jpg",
    "3_scenery.jpg",
    "4_palace.jpg",
    "5_swing.jpg"
]

function write_hex(filename, arr) 
    H, W = size(arr)
    open(filename, "w") do f
        for y in 1:H, x in 1:W
            println(f, string(round(Int, arr[y, x]), base=16, pad=2))
        end
    end
end

# set the high and low cut offs for double thresholding
# separates edges from background noise
function process_image(img_path, out_dir; T_high=100, T_low=40)
    mkpath(out_dir)
    img = load(img_path)
    H, W = size(img)
    gray = zeros(Int, H, W)
    mag = zeros(Int, H, W)
    hd = zeros(Int, H, W)
    hs = zeros(Int, H, W)
    blur_h = zeros(Int, H, W)
    blurred = zeros(Int, H, W)
    dir = zeros(Int, H, W)
    nms = zeros(Int, H, W)
    thresh = zeros(Int, H, W)
    final_edges = zeros(Int, H, W)
    # converts image into grayscale
    for x in 1:W, y in 1:H
        r = round(Int, red(img[y, x]) * 255)
        g = round(Int, green(img[y, x]) * 255)
        b = round(Int, blue(img[y, x]) * 255)
        gray[y, x] = (77 * r + 150 * g + 29 * b) >> 8
    end 

    # given sigma = 0.85, our gaussian kernel 
    # become [1,2,1; 2,4,2; 1,2,1]
    # we can split the kernel into 1D forms
    # we first slide in the horizontal kernel [1, 2, 1]
    for x in 2:(W - 1), y in 1:H
        blur_h[y ,x] = gray[y, x - 1] + 2*gray[y, x] + gray[y, x + 1]
    end

    # we then slide in the vertical kernel [1; 2; 1]
    # and shift bits by 4 to normalise
    for x in 2:(W - 1), y in 2:(H - 1)
        blurred[y, x] = div(blur_h[y - 1, x] + 2*blur_h[y, x] + blur_h[y + 1, x], 16) 
    end

    # the sobel filter can also be split into 1D kernels
    # such that the horizontal kernel is [-1, 0, 1]
    # and the vertical kernel becomes [1; 2; 1]
    for x in 2:(W-1), y in 1:H
        hd[y, x] = blurred[y, x + 1] - blurred[y, x - 1]
        hs[y, x] = blurred[y, x - 1] + 2*blurred[y, x] + blurred[y, x + 1]
    end


    # Sobel filtering and gradient edirection (quantised)
    for x in 2:(W-1), y in 2:(H-1)
        gx = hd[y - 1, x] + 2*hd[y, x] + hd[y + 1, x]   
        gy = hs[y + 1, x] - hs[y - 1, x]
        abs_gx = abs(gx)
        abs_gy = abs(gy)
        mag[y, x] = min(abs_gx + abs_gy, 255)
        gy_scaled = abs_gy << 7
        # if horizontal gradient = 0, compare left and right
        if gy_scaled <= 53 * abs_gx
            dir[y, x] = 0
        # if vertical gradient = 90, then compare top and bottom 
        elseif gy_scaled >= 309 * abs_gx
            dir[y, x] = 2 
        # if diagonal gradient = 45, then compare top left and bottom right
        elseif (gx > 0 && gy > 0) || (gx < 0 && gy < 0)
            dir[y, x] = 1
        # if diagonal gradient = 135, then compare top right and bottom left
        else
            dir[y, x] = 3
        end
    end

    # Line thinning via NMS 
    # Compare the neighbouring pixels with respect to its direction
    # If neighbouring pixels have lower strength (magnitude) compared to its center
    # then set the neighbours to 0, and only the strongest pixel remains
    for x in 3:(W- 2), y in 3:(H - 2) 
        m = mag[y, x]
        d = dir[y, x]
        if d == 0
            n1, n2 = mag[y, x - 1], mag[y, x + 1]
        elseif d == 1
            n1, n2 = mag[y - 1, x - 1], mag[y + 1, x + 1]
        elseif d == 2
            n1, n2 = mag[y - 1, x], mag[y + 1, x]
        else 
            n1, n2 = mag[y - 1, x + 1], mag[y + 1, x - 1]
        end

        if m >= n1 && m >= n2
            nms[y, x] = m
        else 
            nms[y, x] = 0
        end
    end

    # double thresholding
    # sort every pixel into 3 categories:
    # 255 - strong - definitely an edge
    # 128 - weak - maybe an edge
    # 0 - suppressed - background noise - throw away
    for x in 3:(W-2), y in 3:(H-2)
        val = nms[y, x]
        if val >= T_high
            thresh[y, x] = 255 
        elseif val >= T_low
            thresh[y, x] = 128
        else
            thresh[y, x] = 0
        end
    end

    # hystersis - edge connection
    # turn the image into pure black (255) and white (0), i.e. binary
    # if a weak pixel (128) is touching a strong pixel (255), keep it (255) 
    # to connect to broken lines
    # if a weak piexel (128) is floating alone, delete it (0) as noise
    for x in 4:(W-3), y in 4:(H-3)
        if thresh[y, x] == 255
            final_edges[y, x] = 255
        elseif thresh[y, x] == 128
            # check if any of the 8 neighbours have a strong edge
            has_strong_neighbor = false
            for dy in -1:1, dx in -1:1
                if thresh[y + dy, x + dx] == 255
                    has_strong_neighbor = true
                    break
                end
            end
            final_edges[y, x] = has_strong_neighbor ? 255 : 0
        else
            final_edges[y, x] = 0
        end
    end
    
    save(joinpath(out_dir, "1_gray_out.png"), Gray.(clamp.(gray ./ 255, 0, 1)))
    save(joinpath(out_dir, "2_gaussian_smoothing.png"), Gray.(clamp.(blurred ./ 255, 0, 1)))
    save(joinpath(out_dir, "3_edges_out_smoothed.png"), Gray.(clamp.(mag ./ 255, 0, 1)))
    save(joinpath(out_dir, "4_nms_out.png"), Gray.(clamp.(nms ./ 255, 0, 1)))
    save(joinpath(out_dir, "5_final.png"), Gray.(clamp.(final_edges ./ 255, 0, 1)))

    open(joinpath(out_dir, "input_rgb.hex"), "w") do f
        for y in 1:H, x in 1:W
            r = round(Int, red(img[y, x]) * 255)
            g = round(Int, green(img[y, x]) * 255)
            b = round(Int, blue(img[y, x]) * 255)
            println(f, string(r, base=16, pad=2) * string(g, base=16, pad=2) * string(b, base=16, pad=2))
        end
    end

    write_hex(joinpath(out_dir, "1_gray.hex"), gray)
    write_hex(joinpath(out_dir, "2_blurred.hex"), blurred)
    write_hex(joinpath(out_dir, "3_edges.hex"), mag)
    write_hex(joinpath(out_dir, "4_direction.hex"), dir)
    write_hex(joinpath(out_dir, "5_nms.hex"), nms)
    write_hex(joinpath(out_dir, "6_final.hex"), final_edges)
    println("Done! Processed $(W) x $(H) image and exported .hex vectors")
end

for file in images
    folder_name = splitext(basename(file))[1]
    process_image(file, joinpath("results", folder_name))
end
