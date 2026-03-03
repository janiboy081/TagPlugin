package de.tags.plugin.gui;
import de.tags.plugin.util.ColorUtil;
import org.bukkit.Material;
import org.bukkit.inventory.*;
import org.bukkit.inventory.meta.ItemMeta;
import java.util.List;
import java.util.stream.Collectors;
public class GUIHelper {
    public static ItemStack buildItem(Material mat, String name, List<String> lore) {
        ItemStack item = new ItemStack(mat);
        ItemMeta meta  = item.getItemMeta();
        if (meta == null) return item;
        meta.setDisplayName(ColorUtil.colorize(name));
        meta.setLore(lore.stream().map(ColorUtil::colorize).collect(Collectors.toList()));
        item.setItemMeta(meta);
        return item;
    }
    public static void fillBorder(Inventory inv, int size) {
        ItemStack g = buildItem(Material.BLACK_STAINED_GLASS_PANE, " ", List.of());
        for (int i = 0; i < 9; i++) { inv.setItem(i, g); inv.setItem(size - 9 + i, g); }
        for (int i = 0; i < size / 9; i++) { inv.setItem(i * 9, g); inv.setItem(i * 9 + 8, g); }
    }
    public static boolean isGlass(ItemStack item) {
        return item != null && item.getType() == Material.BLACK_STAINED_GLASS_PANE;
    }
}
