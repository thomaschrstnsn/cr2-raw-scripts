#!/usr/bin/env fish

# CR2 to JPG Batch Converter
# Converts all Canon CR2 files in current directory and subdirectories to high-quality JPG

function cr2_to_jpg
    # Set default quality if not provided
    set -l quality 95
    set -l concurrent_jobs (nproc)

    # Parse arguments
    argparse 'q/quality=' 'j/jobs=' h/help -- $argv
    or return 1

    if set -q _flag_help
        echo "Usage: cr2_to_jpg [OPTIONS]"
        echo ""
        echo "Options:"
        echo "  -q, --quality QUALITY  JPG quality (1-100, default: 95)"
        echo "  -j, --jobs JOBS        Number of concurrent jobs (default: CPU cores)"
        echo "  -h, --help            Show this help message"
        echo ""
        echo "Converts all CR2 files in current directory and subdirectories to JPG"
        return 0
    end

    if set -q _flag_quality
        set quality $_flag_quality
        if test $quality -lt 1 -o $quality -gt 100
            echo "Error: Quality must be between 1 and 100"
            return 1
        end
    end

    if set -q _flag_jobs
        set concurrent_jobs $_flag_jobs
    end

    # Check for required tools
    if not command -v magick >/dev/null 2>&1
        echo "Error: magick not found. Please install ImageMagick 7+"
        echo "For older ImageMagick versions, use 'convert' instead of 'magick'"
        return 1
    end

    # Find all CR2 files recursively (case insensitive)
    set -l cr2_files (find . -type f \( -iname "*.cr2" \) -print)

    if test (count $cr2_files) -eq 0
        echo "No CR2 files found in current directory or subdirectories"
        return 0
    end

    echo "Found "(count $cr2_files)" CR2 file(s)"
    echo "Converting with quality: $quality%, concurrent jobs: $concurrent_jobs"
    echo ""

    # Function to convert a single file
    function convert_single_cr2
        set -l input_file $argv[1]
        set -l quality $argv[2]

        # Generate output filename (replace .cr2/.CR2 with .jpg, preserve directory structure)
        set -l output_file (string replace -r -i '\.cr2$' '.jpg' $input_file)

        # Skip if output already exists and is newer than input
        if test -f "$output_file" -a "$output_file" -nt "$input_file"
            echo "Skipping $input_file (output exists and is newer)"
            return 0
        end

        echo "Converting: $input_file"

        # Create output directory if it doesn't exist
        set -l output_dir (dirname "$output_file")
        mkdir -p "$output_dir"

        # Convert using ImageMagick 7 directly with high quality settings
        if magick "$input_file" -quality $quality -colorspace sRGB "$output_file"
            echo "✓ Converted: $output_file"
        else
            echo "✗ Failed to convert: $input_file"
            return 1
        end
    end

    # Process files with limited concurrency
    set -l active_jobs 0
    set -l total_files (count $cr2_files)
    set -l completed 0

    for cr2_file in $cr2_files
        # Wait if we've reached max concurrent jobs
        while test $active_jobs -ge $concurrent_jobs
            wait
            set active_jobs (math $active_jobs - 1)
            set completed (math $completed + 1)
        end

        # Start conversion in background
        convert_single_cr2 "$cr2_file" $quality &
        set active_jobs (math $active_jobs + 1)
    end

    # Wait for remaining jobs to complete
    while test $active_jobs -gt 0
        wait
        set active_jobs (math $active_jobs - 1)
        set completed (math $completed + 1)
    end

    echo ""
    echo "Conversion complete! Processed $total_files file(s)"
end

# Run the function if script is executed directly
if test (basename (status filename)) = "cr2_to_jpg.fish"
    cr2_to_jpg $argv
end
