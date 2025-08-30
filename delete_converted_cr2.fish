#!/usr/bin/env fish

# Delete Converted CR2 Files
# Safely deletes CR2 files that have corresponding JPG files after user confirmation

function delete_converted_cr2
    # Parse arguments
    argparse f/force d/dry-run h/help -- $argv
    or return 1

    if set -q _flag_help
        echo "Usage: delete_converted_cr2 [OPTIONS]"
        echo ""
        echo "Options:"
        echo "  -f, --force     Skip confirmation prompt (dangerous!)"
        echo "  -d, --dry-run   Show what would be deleted without actually deleting"
        echo "  -h, --help      Show this help message"
        echo ""
        echo "Deletes CR2 files that have corresponding JPG files in the same location"
        echo "Searches recursively in current directory and subdirectories"
        return 0
    end

    # Find all CR2 files recursively (case insensitive)
    set -l cr2_files (find . -type f \( -iname "*.cr2" \) -print)

    if test (count $cr2_files) -eq 0
        echo "No CR2 files found in current directory or subdirectories"
        return 0
    end

    echo "Scanning "(count $cr2_files)" CR2 file(s) for corresponding JPG files..."
    echo ""

    # Find CR2 files that have corresponding JPG files
    set -l files_to_delete
    set -l files_without_jpg

    for cr2_file in $cr2_files
        # Generate corresponding JPG filename (case insensitive replacement)
        set -l jpg_file (string replace -r -i '\.cr2$' '.jpg' $cr2_file)

        if test -f "$jpg_file"
            # Check if JPG is newer than or same age as CR2 (safety check)
            if test "$jpg_file" -nt "$cr2_file" -o "$jpg_file" -ef "$cr2_file"
                set -a files_to_delete "$cr2_file"
            else
                echo "⚠️  Warning: JPG is older than CR2, skipping: $cr2_file"
                set -a files_without_jpg "$cr2_file"
            end
        else
            set -a files_without_jpg "$cr2_file"
        end
    end

    # Report findings
    if test (count $files_to_delete) -eq 0
        echo "No CR2 files found with corresponding JPG files"
        if test (count $files_without_jpg) -gt 0
            echo ""
            echo "CR2 files without corresponding JPG files: "(count $files_without_jpg)
            if test (count $files_without_jpg) -le 10
                for file in $files_without_jpg
                    echo "  - $file"
                end
            else
                echo "  (too many to list - "(count $files_without_jpg)" files)"
            end
        end
        return 0
    end

    echo "Found "(count $files_to_delete)" CR2 file(s) with corresponding JPG files:"
    echo ""

    # Show files that would be deleted
    for cr2_file in $files_to_delete
        set -l jpg_file (string replace -r -i '\.cr2$' '.jpg' $cr2_file)
        set -l cr2_size (du -h "$cr2_file" | cut -f1)
        set -l jpg_size (du -h "$jpg_file" | cut -f1)
        echo "  📷 $cr2_file ($cr2_size) → 🖼️  $(basename $jpg_file) ($jpg_size)"
    end

    echo ""

    # Calculate total space that would be freed
    set -l total_size 0
    for cr2_file in $files_to_delete
        set -l file_size (stat -f%z "$cr2_file" 2>/dev/null || stat -c%s "$cr2_file" 2>/dev/null || echo 0)
        set total_size (math $total_size + $file_size)
    end

    # Convert bytes to human readable format
    set -l total_readable
    if test $total_size -gt 1073741824 # > 1GB
        set total_readable (math --scale=1 $total_size / 1073741824)"GB"
    else if test $total_size -gt 1048576 # > 1MB
        set total_readable (math --scale=1 $total_size / 1048576)"MB"
    else if test $total_size -gt 1024 # > 1KB
        set total_readable (math --scale=1 $total_size / 1024)"KB"
    else
        set total_readable $total_size"B"
    end

    echo "Total space to be freed: $total_readable"

    if test (count $files_without_jpg) -gt 0
        echo ""
        echo "CR2 files that will be kept (no corresponding JPG): "(count $files_without_jpg)
    end

    # Dry run mode
    if set -q _flag_dry_run
        echo ""
        echo "🔍 DRY RUN MODE - No files were actually deleted"
        return 0
    end

    # Confirmation prompt (unless force flag is used)
    if not set -q _flag_force
        echo ""
        echo "⚠️  WARNING: This action cannot be undone!"
        echo ""
        read -P "Do you want to delete these "(count $files_to_delete)" CR2 files? [y/N] " -l confirmation

        if test "$confirmation" != y -a "$confirmation" != Y -a "$confirmation" != yes -a "$confirmation" != YES
            echo "Operation cancelled"
            return 0
        end
    end

    # Delete files
    echo ""
    echo "Deleting files..."

    set -l deleted_count 0
    set -l failed_count 0

    for cr2_file in $files_to_delete
        if rm "$cr2_file"
            echo "✓ Deleted: $cr2_file"
            set deleted_count (math $deleted_count + 1)
        else
            echo "✗ Failed to delete: $cr2_file"
            set failed_count (math $failed_count + 1)
        end
    end

    echo ""
    echo "Operation complete!"
    echo "✓ Successfully deleted: $deleted_count file(s)"
    if test $failed_count -gt 0
        echo "✗ Failed to delete: $failed_count file(s)"
    end
    echo "💾 Space freed: $total_readable"
end

# Run the function if script is executed directly
if test (basename (status filename)) = "delete_converted_cr2.fish"
    delete_converted_cr2 $argv
end
