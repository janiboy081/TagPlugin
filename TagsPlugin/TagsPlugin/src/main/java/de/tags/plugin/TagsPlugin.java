package de.tags.plugin;
import de.tags.plugin.command.TagsCommand;
import de.tags.plugin.listener.*;
import de.tags.plugin.manager.*;
import org.bukkit.plugin.java.JavaPlugin;
public class TagsPlugin extends JavaPlugin {
    private static TagsPlugin instance;
    private TagManager tagManager;
    private TeamTagManager teamTagManager;
    private ChatInputManager chatInputManager;
    @Override
    public void onEnable() {
        instance = this;
        saveDefaultConfig();
        tagManager       = new TagManager(this);
        teamTagManager   = new TeamTagManager(this);
        chatInputManager = new ChatInputManager();
        getCommand("tags").setExecutor(new TagsCommand(this));
        getServer().getPluginManager().registerEvents(new GUIClickListener(this), this);
        getServer().getPluginManager().registerEvents(new ChatListener(this), this);
        getLogger().info("TagsPlugin v2.0.0 gestartet!");
    }
    @Override
    public void onDisable() {
        if (tagManager != null)     tagManager.save();
        if (teamTagManager != null) teamTagManager.save();
    }
    public static TagsPlugin getInstance()        { return instance; }
    public TagManager getTagManager()             { return tagManager; }
    public TeamTagManager getTeamTagManager()     { return teamTagManager; }
    public ChatInputManager getChatInputManager() { return chatInputManager; }
}
