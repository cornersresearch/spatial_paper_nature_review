# File for functions

# Function to be used for saving a gg object (ie chart) to a ppt file
# this process is additive: running this function twice on the same image
# will append another slide to the same ppt file, so feel free to delete "bad batches"
# COMMENTED OUT UNTIL YOU CHOOSE TO USE IT OR REMOVE IT

# save_to_pp <- function(category, gg, width = 9.6, height = 4.95){
#   # Initialize PowerPoint slide
#   ggplot_dml <- rvg::dml(ggobj = gg)
#   ppt_path <- here::here("slides", paste0("gasc_draft.pptx"))
  
#   if (!file.exists(ppt_path)) {
#     ppt <- officer::read_pptx()
#   } else {
#     ppt <- officer::read_pptx(ppt_path)
#   }
#   slide <- officer::add_slide(ppt, layout = "Title and Content")
  
#   # Add your ggplot_dml object to the slide
#   officer::ph_with(slide, ggplot_dml, location = officer::ph_location(
#     width = width, height = height, left = 0.5, top = 1
#   ))
  
#   # Save the PowerPoint presentation to a file
#   print(ppt_path)
#   base::print(ppt, target = ppt_path)
  
#   # return the plot
#   return(gg)
# }
